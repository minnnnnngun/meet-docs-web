import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../audio/audio_preparer.dart';
import 'ai_client.dart';
import 'prompts.dart';

/// 정리 중간 서버(Cloudflare Worker) 주소. 비우면 Claude를 쓰지 않는다.
const claudeWorkerUrl = String.fromEnvironment(
  'CLAUDE_WORKER_URL',
  defaultValue: 'https://meetdocs-claude.meetdocs-claude-worker.workers.dev',
);

/// 회의록 정리는 Claude(중간 서버 경유)로 먼저 하고, 안 되면 [inner](Gemini)로 한다.
/// 받아쓰기는 늘 [inner]가 한다(Claude는 음성을 받지 않는다).
class ClaudeFirstAnalysis implements AiClient {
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
  }) async {
    if (enabled && workerUrl.isNotEmpty) {
      try {
        final text = await _claude(
          analyzePrompt(
            rawText,
            sectionTitles,
            participants: participants,
            terms: terms,
          ),
        );
        if (text != null) return text;
      } catch (e) {
        debugPrint('Claude 정리 실패, Gemini로 정리: $e');
      }
    }
    return inner.analyzeRaw(
      rawText,
      sectionTitles,
      participants: participants,
      terms: terms,
    );
  }

  Future<String?> _claude(String prompt) async {
    final token = await idToken();
    if (token == null) return null;
    final res = await _http
        .post(
          Uri.parse(workerUrl),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'prompt': prompt}),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) {
      debugPrint('Claude 중간 서버 응답 ${res.statusCode}');
      return null;
    }
    final text = (jsonDecode(utf8.decode(res.bodyBytes)) as Map)['text'];
    return text is String && text.trim().isNotEmpty ? text : null;
  }
}
