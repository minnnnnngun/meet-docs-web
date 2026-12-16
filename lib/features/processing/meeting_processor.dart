import 'package:flutter/foundation.dart';

import '../meeting/data/meeting_repository.dart';
import 'ai/agenda_parser.dart';
import 'ai/ai_client.dart';
import 'ai/quota.dart';
import 'audio/audio_preparer.dart';

const _minuteLimitMessage = 'AI 사용량이 잠시 몰렸습니다. 1분쯤 뒤 다시 시도해 주세요';
const _genericMessage = '처리 중 오류가 발생했습니다. 다시 시도해 주세요';

/// 브라우저에서 음성 → 받아쓰기 → 안건 정리 → 저장을 실행한다.
/// 예외를 밖으로 던지지 않고, 실패는 회의 문서의 status/error로 남긴다.
class MeetingProcessor {
  MeetingProcessor(
    this._repo,
    this._preparer,
    this._ai, {
    this.retryDelay = const Duration(seconds: 5),
    this.rateLimitDelay = const Duration(seconds: 60),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final MeetingRepository _repo;
  final AudioPreparer _preparer;
  final AiClient _ai;
  final Duration retryDelay;

  /// 분당 한도에 걸리면 이만큼 기다렸다가 한 번 더 시도한다.
  final Duration rateLimitDelay;
  final DateTime Function() _now;

  /// 성공하면 true. 실패는 회의 문서에 남기고 false.
  Future<bool> processAudio(
    String meetingId,
    Uint8List bytes,
    String fileName,
    List<String> sectionTitles, {
    List<String> participants = const [],
    List<String> terms = const [],
  }) => _guard(meetingId, () async {
    final watch = Stopwatch()..start();
    final audio = await _preparer.prepare(bytes, fileName);
    final total = audio.chunks.length;
    await _repo.updateProgress(meetingId, done: 0, total: total);

    // 조각을 최대 [transcribeConcurrency]개까지 동시에 받아쓴다.
    // 결과는 조각 순서 자리에 넣어 순서가 섞이지 않는다.
    final parts = List<String>.filled(total, '');
    var next = 0;
    var done = 0;
    // 한 조각이 끝내 실패하면 남은 조각은 새로 시작하지 않는다(한도 낭비 방지).
    var stopped = false;
    Future<void> worker() async {
      while (next < total && !stopped) {
        final i = next++;
        try {
          parts[i] = await _withRetry(
            () => _ai.transcribe(audio.chunks[i], terms: terms),
          );
        } catch (_) {
          stopped = true;
          rethrow;
        }
        done++;
        await _repo.updateProgress(meetingId, done: done, total: total);
      }
    }

    await Future.wait([
      for (var w = 0; w < transcribeConcurrency && w < total; w++) worker(),
    ]);
    // eagerError를 쓰지 않는다: 돌고 있던 조각이 실패 기록 뒤에 진행률을 다시
    // 써서 상태를 "변환 중"으로 되돌리지 않도록, 모두 멈춘 뒤에 실패를 알린다.

    final rawText = parts.map((p) => p.trim()).join('\n');
    await _repo.saveTranscript(
      meetingId,
      rawText,
      durationSec: audio.durationSec,
      transcribeSec: watch.elapsed.inSeconds,
      chunks: total,
    );
    await _analyze(meetingId, rawText, sectionTitles, participants, terms);
  });

  Future<bool> reanalyze(
    String meetingId,
    String rawText,
    List<String> sectionTitles, {
    List<String> participants = const [],
    List<String> terms = const [],
  }) => _guard(meetingId, () async {
    await _repo.updateRawText(meetingId, rawText);
    await _repo.setAnalyzing(meetingId);
    await _analyze(meetingId, rawText, sectionTitles, participants, terms);
  });

  Future<void> _analyze(
    String meetingId,
    String rawText,
    List<String> sectionTitles,
    List<String> participants,
    List<String> terms,
  ) async {
    final watch = Stopwatch()..start();
    final json = await _withRetry(
      () => _ai.analyzeRaw(
        rawText,
        sectionTitles,
        participants: participants,
        terms: terms,
      ),
    );
    await _repo.saveAgenda(
      meetingId,
      parseAgenda(json),
      analyzeSec: watch.elapsed.inSeconds,
    );
  }

  /// 한 번 실패하면 잠시 뒤 한 번만 다시 시도한다(결과 형식 오류는 재시도 안 함).
  Future<T> _withRetry<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on UserFacingException {
      rethrow;
    } on RateLimitException catch (e) {
      if (e.daily) rethrow; // 하루 한도는 기다려도 소용없다.
      await Future<void>.delayed(rateLimitDelay);
      return call();
    } catch (_) {
      await Future<void>.delayed(retryDelay);
      return call();
    }
  }

  Future<bool> _guard(String meetingId, Future<void> Function() run) async {
    try {
      await run();
      return true;
    } catch (e, st) {
      debugPrint('회의 처리 실패($meetingId): $e\n$st');
      final message = switch (e) {
        UserFacingException(:final message) => message,
        AudioTooLongException(:final message) => message,
        RateLimitException(daily: true) => dailyLimitMessage(_now()),
        RateLimitException() => _minuteLimitMessage,
        _ => _genericMessage,
      };
      try {
        await _repo.markFailed(meetingId, message);
      } catch (_) {
        // 회의가 이미 삭제됐거나 오프라인 — 기록할 곳이 없다.
      }
      return false;
    }
  }
}
