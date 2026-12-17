// v8 (2026-12-17): regroup — 양식을 바꿀 때 원문 대신 정리된 안건을 새 제목에 맞춰 다시 나눈다.
// v6 (2026-12-16): 길이와 상관없이 조각이 2개 이상이면 앞부분을 먼저 정리한다(사용자 요청).
//   받아쓰기가 한 차례에 끝나는 회의는 조각 절반에서 나눈다.
// v5 (2026-12-16): 받아쓰기가 여러 차례 도는 긴 회의는 앞부분이 받아써지는 대로 먼저 정리하고,
//   다 받아쓴 뒤에는 뒷부분만 정리해 합친다(splitPoint, mergeAgendaParts). 앞부분 정리가 실패하면
//   예전처럼 전체를 한 번에 정리한다. 정리 중 미리보기를 회의 문서에도 남겨 다른 탭·기기에서도 보인다.
// v4 (2026-12-16): 회의마다 실제로 보낸 음성 형식(processing.audio)과 정리한 곳
//   (processing.analyzer: claude-fast | claude | gemini)을 남긴다.
// v2 (2026-12-16): 압축(Opus) 조각을 AI가 읽지 못하면 그 조각을 WAV로 다시 보내고,
//   이후 조각도 WAV로 보낸다(_transcribeChunk).
// v3 (2026-12-16): 조각이 압축되는 대로(audio.pending) 받아쓰기를 시작한다. 동시 처리 수·
//   진행률·조각 순서는 그대로다. 정리 결과를 생기는 대로 onAnalysisText로 알리고(Claude),
//   받아쓰기·정리에 걸린 시간을 회의에 남긴다.
import 'package:flutter/foundation.dart';

import '../meeting/data/meeting_repository.dart';
import '../meeting/model/meeting_model.dart';
import 'ai/agenda_merge.dart';
import 'ai/prompts.dart';
import 'ai/agenda_parser.dart';
import 'ai/ai_client.dart';
import 'ai/partial_agenda.dart';
import 'ai/quota.dart';
import 'audio/audio_preparer.dart';

const _minuteLimitMessage = 'AI 사용량이 잠시 몰렸습니다. 1분쯤 뒤 다시 시도해 주세요';
const _genericMessage = '처리 중 오류가 발생했습니다. 다시 시도해 주세요';

/// 앞부분으로 먼저 정리할 조각 수(0이면 나누지 않음: 조각이 1개).
/// 받아쓰기가 한 차례에 끝나면(조각 수 ≤ 동시 처리 수) 절반에서 나누고,
/// 여러 차례 돌면 차례 경계에서 나눠 앞부분 정리가 남은 차례를 받아쓰는 동안 돌게 한다.
int splitPoint(int total, int concurrency) {
  final c = concurrency < 1 ? 1 : concurrency;
  if (total < 2) return 0;
  if (total <= c) return total ~/ 2;
  final rounds = (total ~/ 2) ~/ c;
  final h = c * (rounds < 1 ? 1 : rounds);
  return h < total ? h : 0;
}

/// 먼저 정리한 앞부분.
typedef _FirstPart = ({List<AgendaItem> items, String text, String? engine});

/// 정리한 곳이 둘이면 더 느린 쪽(gemini > claude > claude-fast)을 남긴다.
String? _slower(String? a, String? b) {
  const rank = {'claude-fast': 0, 'claude': 1, 'gemini': 2};
  if (a == null) return b;
  if (b == null) return a;
  return (rank[a] ?? 3) >= (rank[b] ?? 3) ? a : b;
}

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
    final finished = List<bool>.filled(total, false);
    final split = splitPoint(total, transcribeConcurrency);
    final preview = _Preview(_repo, onAnalysisText, meetingId);
    Future<_FirstPart?>? first;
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
          finished[i] = true;
          // 앞부분을 다 받아쓰면 남은 조각을 받아쓰는 동안 먼저 정리한다.
          if (split > 0 &&
              first == null &&
              finished.take(split).every((f) => f)) {
            first = _analyzeFirstPart(
              _joinParts(parts.take(split)),
              sectionTitles,
              participants,
              terms,
              preview,
            );
          }
        } catch (_) {
          stopped = true;
          rethrow;
        }
        done++;
        await _repo.updateProgress(meetingId, done: done, total: total);
      }
    }

    try {
      await Future.wait([
        for (var w = 0; w < transcribeConcurrency && w < total; w++) worker(),
      ]);
    } catch (_) {
      await preview.close(); // 앞부분 정리가 돌고 있어도 더는 보여 주지 않는다.
      rethrow;
    }
    // eagerError를 쓰지 않는다: 돌고 있던 조각이 실패 기록 뒤에 진행률을 다시
    // 써서 상태를 "변환 중"으로 되돌리지 않도록, 모두 멈춘 뒤에 실패를 알린다.

    final rawText = _joinParts(parts);
    await _repo.saveTranscript(
      meetingId,
      rawText,
      durationSec: audio.durationSec,
      transcribeSec: watch.elapsed.inSeconds,
      chunks: total,
      audioFormat: (formats.toList()..sort()).join('+'),
    );
    await _analyze(
      meetingId,
      rawText,
      sectionTitles,
      participants,
      terms,
      preview: preview,
      first: first,
      secondText: split > 0 ? _joinParts(parts.skip(split)) : null,
    );
  });

  static String _joinParts(Iterable<String> parts) =>
      parts.map((p) => p.trim()).join('\n');

  /// 앞부분을 먼저 정리한다. 실패하면 null(나중에 전체를 한 번에 정리한다).
  Future<_FirstPart?> _analyzeFirstPart(
    String text,
    List<String> sectionTitles,
    List<String> participants,
    List<String> terms,
    _Preview preview,
  ) async {
    try {
      String? engine;
      final json = await _ai.analyzeRaw(
        text,
        sectionTitles,
        participants: participants,
        terms: terms,
        firstPart: true,
        onPartial: preview.show,
        onEngine: (e) => engine = e,
      );
      final items = parseAgenda(json);
      preview.show(json);
      return (items: items, text: json, engine: engine);
    } catch (e) {
      debugPrint('앞부분 먼저 정리 실패, 다 받아쓴 뒤 한 번에 정리: $e');
      preview.show('');
      return null;
    }
  }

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

  /// 정리된 안건을 새 양식의 안건 제목에 맞춰 다시 나눈다. 원문 전체 대신 정리된 안건을
  /// 읽어서 빠르다. 원문은 건드리지 않는다.
  Future<bool> regroup(
    String meetingId,
    List<AgendaItem> items,
    List<String> sectionTitles, {
    List<String> participants = const [],
    List<String> terms = const [],
  }) => _guard(meetingId, () async {
    await _repo.setAnalyzing(meetingId);
    await _analyze(
      meetingId,
      regroupSource(items),
      sectionTitles,
      participants,
      terms,
    );
  });

  /// [first]가 있으면(긴 회의) 앞부분 결과에 이어 [secondText](뒷부분)만 정리해 합친다.
  Future<void> _analyze(
    String meetingId,
    String rawText,
    List<String> sectionTitles,
    List<String> participants,
    List<String> terms, {
    _Preview? preview,
    Future<_FirstPart?>? first,
    String? secondText,
  }) async {
    final watch = Stopwatch()..start();
    final pv = preview ?? _Preview(_repo, onAnalysisText, meetingId);
    try {
      List<AgendaItem>? items;
      String? engine;
      final earlier = first == null ? null : await first;
      if (earlier != null && secondText != null) {
        try {
          String? later;
          final json = await _withRetry(
            () => _ai.analyzeRaw(
              secondText,
              sectionTitles,
              participants: participants,
              terms: terms,
              earlier: earlier.items,
              onPartial: (t) =>
                  pv.show(t.isEmpty ? earlier.text : '${earlier.text}\n$t'),
              onEngine: (e) => later = e,
            ),
          );
          items = mergeAgendaParts(
            earlier.items,
            parseAgenda(json),
            sectionTitles,
          );
          engine = _slower(earlier.engine, later);
        } catch (e) {
          debugPrint('뒷부분 정리 실패, 전체를 한 번에 정리: $e');
          pv.show('');
        }
      }
      if (items == null) {
        final json = await _withRetry(
          () => _ai.analyzeRaw(
            rawText,
            sectionTitles,
            participants: participants,
            terms: terms,
            onPartial: pv.show,
            onEngine: (e) => engine = e,
          ),
        );
        items = parseAgenda(json);
      }
      await pv.flush();
      await _repo.saveAgenda(
        meetingId,
        items,
        analyzeSec: watch.elapsed.inSeconds,
        analyzer: engine,
      );
    } finally {
      await pv.close(); // 저장한 뒤에 지워야 화면이 깜빡이지 않는다.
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

/// 정리 중 미리보기: 이 탭 화면([show])과 회의 문서(다른 탭·기기용)에 알린다.
/// 회의 문서에는 완성된 안건 수나 쓰고 있는 제목이 바뀔 때만 쓴다(쓰기 횟수 절약).
class _Preview {
  _Preview(this._repo, this._show, this._id);

  final MeetingRepository _repo;
  final void Function(String meetingId, String? text)? _show;
  final String _id;
  bool _closed = false;
  String _last = '';
  Future<void> _write = Future.value();

  void show(String text) {
    if (_closed) return;
    _show?.call(_id, text);
    final p = readPartialAgenda(text);
    final key = '${p.finished.length}|${p.drafting ?? ''}';
    if (key == _last) return;
    _last = key;
    _write = _write.then((_) async {
      if (_closed) return;
      try {
        await _repo.savePreview(_id, p.finished, p.drafting);
      } catch (_) {
        // 미리보기는 못 써도 처리는 계속한다.
      }
    });
  }

  /// 밀린 미리보기 쓰기가 끝나기를 기다린다.
  Future<void> flush() => _write;

  /// 더는 보여 주지 않는다. 이 탭 화면의 미리보기도 지운다.
  Future<void> close() async {
    _closed = true;
    await _write;
    _show?.call(_id, null);
  }
}
