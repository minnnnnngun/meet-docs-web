// v4 (2026-12-16): 회의마다 실제로 보낸 음성 형식(processing.audio)과 정리한 곳
//   (processing.analyzer: claude-fast | claude | gemini)을 남긴다.
// v2 (2026-12-16): 압축(Opus) 조각을 AI가 읽지 못하면 그 조각을 WAV로 다시 보내고,
//   이후 조각도 WAV로 보낸다(_transcribeChunk).
// v3 (2026-12-16): 조각이 압축되는 대로(audio.pending) 받아쓰기를 시작한다. 동시 처리 수·
//   진행률·조각 순서는 그대로다. 정리 결과를 생기는 대로 onAnalysisText로 알리고(Claude),
//   받아쓰기·정리에 걸린 시간을 회의에 남긴다.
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
    this.onAnalysisText,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// 정리 결과가 생기는 대로(Claude) 회의별로 알린다. 끝나면 null.
  final void Function(String meetingId, String? text)? onAnalysisText;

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
    final total = audio.length;
    await _repo.updateProgress(meetingId, done: 0, total: total);

    // 조각을 최대 [transcribeConcurrency]개까지 동시에 받아쓴다.
    // 결과는 조각 순서 자리에 넣어 순서가 섞이지 않는다.
    final parts = List<String>.filled(total, '');
    var next = 0;
    var done = 0;
    // 한 조각이 끝내 실패하면 남은 조각은 새로 시작하지 않는다(한도 낭비 방지).
    var stopped = false;
    final formats = <String>{}; // 실제로 보낸 음성 형식(기록용).
    Future<void> worker() async {
      while (next < total && !stopped) {
        final i = next++;
        try {
          final chunk = await audio.pending[i]; // 압축이 끝나기를 기다린다.
          parts[i] = await _withRetry(
            () => _transcribeChunk(chunk, terms, formats),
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
      audioFormat: (formats.toList()..sort()).join('+'),
    );
    await _analyze(meetingId, rawText, sectionTitles, participants, terms);
  });

  /// 압축 조각을 AI가 거절한 적이 있으면 true — 이후로는 처음부터 WAV로 보낸다.
  bool _compressedRejected = false;

  /// [formats]에 실제로 보낸 형식을 남긴다: opus(압축), wav, original(원본 파일).
  Future<String> _transcribeChunk(
    AudioChunk chunk,
    List<String> terms,
    Set<String> formats,
  ) async {
    final fallback = chunk.fallback;
    if (fallback != null && _compressedRejected) {
      formats.add('wav');
      return _ai.transcribe(await fallback(), terms: terms);
    }
    try {
      final text = await _ai.transcribe(chunk, terms: terms);
      formats.add(
        fallback != null
            ? 'opus'
            : chunk.mimeType == 'audio/wav'
            ? 'wav'
            : 'original',
      );
      return text;
    } on RateLimitException {
      rethrow;
    } on UserFacingException {
      rethrow;
    } catch (e) {
      if (fallback == null) rethrow;
      debugPrint('압축 음성 받아쓰기 실패, WAV로 다시 보냄: $e');
      _compressedRejected = true;
      formats.add('wav');
      return _ai.transcribe(await fallback(), terms: terms);
    }
  }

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
    final show = onAnalysisText;
    String? engine;
    try {
      final json = await _withRetry(
        () => _ai.analyzeRaw(
          rawText,
          sectionTitles,
          participants: participants,
          terms: terms,
          onPartial: show == null ? null : (t) => show(meetingId, t),
          onEngine: (e) => engine = e,
        ),
      );
      await _repo.saveAgenda(
        meetingId,
        parseAgenda(json),
        analyzeSec: watch.elapsed.inSeconds,
        analyzer: engine,
      );
    } finally {
      show?.call(meetingId, null); // 저장한 뒤에 지워야 화면이 깜빡이지 않는다.
    }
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
