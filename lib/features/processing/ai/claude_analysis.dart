// v11 (2026-12-21): writeJson — HWP 양식 칸 글을 Claude로 먼저 쓰고, 안 되면 Gemini로.
// v5 (2026-12-16): 긴 회의를 둘로 나눠 정리할 때 앞부분·뒷부분 정보(firstPart, earlier)를 지시에 넘긴다.
// v4 (2026-12-16): 실제로 정리한 곳(claude-fast | claude | gemini)을 onEngine으로 알린다.
// v3 (2026-12-16): 워커에 stream: true로 요청해 정리 글을 생기는 대로 받고(NDJSON),
//   onPartial로 화면에 알린다. 예전 워커처럼 JSON 한 번에 오면 그대로 읽는다.
//   스트림이 오류로 끝나거나 끊기면 예전처럼 Gemini로 정리한다.
import 'dart:convert';
import '../../meeting/model/meeting_model.dart';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../audio/audio_preparer.dart';
import 'ai_client.dart';
import 'json_writer.dart';
import 'prompts.dart';

/// 정리 중간 서버(Cloudflare Worker) 주소. 비우면 Claude를 쓰지 않는다.
const claudeWorkerUrl = String.fromEnvironment(
  'CLAUDE_WORKER_URL',
  defaultValue: 'https://meetdocs-claude.meetdocs-claude-worker.workers.dev',
);

/// 회의록 정리는 Claude(중간 서버 경유)로 먼저 하고, 안 되면 [inner](Gemini)로 한다.
/// 받아쓰기는 늘 [inner]가 한다(Claude는 음성을 받지 않는다).
class ClaudeFirstAnalysis implements AiClient, JsonWriter {
  ClaudeFirstAnalysis({
    required this.inner,
    required this.workerUrl,
    required this.enabled,
    required this.idToken,
    http.Client? client,
  }) : _http = client ?? http.Client();

  final AiClient inner;
  final String workerUrl;

  /// 팀원일 때만 true(체험 사용자는 Gemini만 쓴다).
  final bool enabled;
  final Future<String?> Function() idToken;
  final http.Client _http;

  /// Opus는 긴 원문을 정리하는 데 1~2분 걸릴 수 있다.
  static const _timeout = Duration(minutes: 4);

  @override
  Future<String> transcribe(
    AudioChunk chunk, {
    String? previousTail,
    List<String> terms = const [],
  }) => inner.transcribe(chunk, previousTail: previousTail, terms: terms);

  @override
  Future<String> analyzeRaw(
    String rawText,
    List<String> sectionTitles, {
    List<String> participants = const [],
    List<String> terms = const [],
    void Function(String text)? onPartial,
    void Function(String engine)? onEngine,
    bool firstPart = false,
    List<AgendaItem> earlier = const [],
  }) async {
    if (enabled && workerUrl.isNotEmpty) {
      try {
        final text = await _claude(
          analyzePrompt(
            rawText,
            sectionTitles,
            participants: participants,
            terms: terms,
            firstPart: firstPart,
            earlier: earlier,
          ),
          onPartial,
          onEngine,
        ).timeout(_timeout);
        if (text != null) return text;
      } catch (e) {
        debugPrint('Claude 정리 실패, Gemini로 정리: $e');
        onPartial?.call(''); // 보여 주던 중간 결과를 지운다.
      }
    }
    return inner.analyzeRaw(
      rawText,
      sectionTitles,
      participants: participants,
      terms: terms,
      onEngine: onEngine,
      firstPart: firstPart,
      earlier: earlier,
    );
  }

  /// HWP 양식 칸 글처럼 짧은 JSON 글: Claude로 먼저 쓰고, 안 되면 [inner](Gemini)로.
  @override
  Future<String> writeJson(String prompt) async {
    if (enabled && workerUrl.isNotEmpty) {
      try {
        final text = await _claude(
          prompt,
          null,
          null,
        ).timeout(const Duration(minutes: 2));
        if (text != null) return text;
      } catch (e) {
        debugPrint('Claude 글쓰기 실패, Gemini로: $e');
      }
    }
    final i = inner;
    if (i is JsonWriter) return (i as JsonWriter).writeJson(prompt);
    throw UnsupportedError('글을 쓸 AI가 없어요');
  }

  /// 중간 서버에 글이 생기는 대로 보내 달라고 한다(NDJSON). 예전 서버처럼
  /// JSON 한 번에 오면 그대로 읽는다. [onPartial]에는 지금까지 받은 글 전체를 준다.
  Future<String?> _claude(
    String prompt,
    void Function(String text)? onPartial,
    void Function(String engine)? onEngine,
  ) async {
    final token = await idToken();
    if (token == null) return null;
    final req = http.Request('POST', Uri.parse(workerUrl))
      ..headers.addAll({
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      })
      ..body = jsonEncode({'prompt': prompt, 'stream': true});
    final res = await _http.send(req);
    if (res.statusCode != 200) {
      debugPrint('Claude 중간 서버 응답 ${res.statusCode}');
      await res.stream.drain<void>();
      return null;
    }
    final type = res.headers['content-type'] ?? '';
    if (!type.contains('ndjson')) {
      final body = await res.stream.bytesToString();
      final text = (jsonDecode(body) as Map)['text'];
      if (text is! String || text.trim().isEmpty) return null;
      onEngine?.call('claude');
      return text;
    }

    final buf = StringBuffer();
    final sinceShown = Stopwatch()..start();
    await for (final line
        in res.stream.transform(utf8.decoder).transform(const LineSplitter())) {
      if (line.trim().isEmpty) continue;
      final msg = jsonDecode(line) as Map;
      if (msg['t'] case final String t) {
        buf.write(t);
        // 화면을 너무 자주 새로 그리지 않게 0.25초에 한 번만 알린다.
        if (onPartial != null && sinceShown.elapsedMilliseconds >= 250) {
          sinceShown.reset();
          onPartial(buf.toString());
        }
      } else if (msg['reset'] == true) {
        buf.clear();
        onPartial?.call('');
      } else if (msg['done'] == true) {
        final text = msg['text'];
        if (text is! String || text.trim().isEmpty) return null;
        onEngine?.call(msg['speed'] == 'fast' ? 'claude-fast' : 'claude');
        return text;
      } else if (msg['error'] != null) {
        debugPrint('Claude 정리 실패: ${msg['error']}');
        return null;
      }
    }
    return null; // 끝 신호 없이 끊겼다.
  }
}
