import 'package:flutter/foundation.dart';

import '../meeting/data/meeting_repository.dart';
import 'ai/agenda_parser.dart';
import 'ai/ai_client.dart';
import 'audio/audio_preparer.dart';

const _rateLimitMessage = 'AI 사용 한도를 넘었습니다. 잠시 후 다시 시도해 주세요';
const _genericMessage = '처리 중 오류가 발생했습니다. 다시 시도해 주세요';

/// 다음 조각 받아쓰기에 넘길 앞 결과의 끝부분 길이(글자).
const _tailLength = 500;

/// 브라우저에서 음성 → 받아쓰기 → 안건 정리 → 저장을 실행한다.
/// 예외를 밖으로 던지지 않고, 실패는 회의 문서의 status/error로 남긴다.
class MeetingProcessor {
  MeetingProcessor(
    this._repo,
    this._preparer,
    this._ai, {
    this.retryDelay = const Duration(seconds: 5),
  });

  final MeetingRepository _repo;
  final AudioPreparer _preparer;
  final AiClient _ai;
  final Duration retryDelay;

  Future<void> processAudio(
    String meetingId,
    Uint8List bytes,
    String fileName,
    List<String> sectionTitles, {
    List<String> participants = const [],
  }) => _guard(meetingId, () async {
    final audio = await _preparer.prepare(bytes, fileName);
    final total = audio.chunks.length;
    await _repo.updateProgress(meetingId, done: 0, total: total);

    final parts = <String>[];
    for (final (i, chunk) in audio.chunks.indexed) {
      final previous = parts.isEmpty ? null : parts.last;
      final tail = previous == null || previous.length <= _tailLength
          ? previous
          : previous.substring(previous.length - _tailLength);
      parts.add(
        await _withRetry(() => _ai.transcribe(chunk, previousTail: tail)),
      );
      await _repo.updateProgress(meetingId, done: i + 1, total: total);
    }

    final rawText = parts.map((p) => p.trim()).join('\n');
    await _repo.saveTranscript(
      meetingId,
      rawText,
      durationSec: audio.durationSec,
    );
    await _analyze(meetingId, rawText, sectionTitles, participants);
  });

  Future<void> reanalyze(
    String meetingId,
    String rawText,
    List<String> sectionTitles, {
    List<String> participants = const [],
  }) => _guard(meetingId, () async {
    await _repo.updateRawText(meetingId, rawText);
    await _repo.setAnalyzing(meetingId);
    await _analyze(meetingId, rawText, sectionTitles, participants);
  });

  Future<void> _analyze(
    String meetingId,
    String rawText,
    List<String> sectionTitles,
    List<String> participants,
  ) async {
    final json = await _withRetry(
      () => _ai.analyzeRaw(rawText, sectionTitles, participants: participants),
    );
    await _repo.saveAgenda(meetingId, parseAgenda(json));
  }

  /// 한 번 실패하면 잠시 뒤 한 번만 다시 시도한다(결과 형식 오류는 재시도 안 함).
  Future<T> _withRetry<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on UserFacingException {
      rethrow;
    } catch (_) {
      await Future<void>.delayed(retryDelay);
      return call();
    }
  }

  Future<void> _guard(String meetingId, Future<void> Function() run) async {
    try {
      await run();
    } catch (e, st) {
      debugPrint('회의 처리 실패($meetingId): $e\n$st');
      final message = switch (e) {
        UserFacingException(:final message) => message,
        AudioTooLongException(:final message) => message,
        RateLimitException() => _rateLimitMessage,
        _ => _genericMessage,
      };
      try {
        await _repo.markFailed(meetingId, message);
      } catch (_) {
        // 회의가 이미 삭제됐거나 오프라인 — 기록할 곳이 없다.
      }
    }
  }
}
