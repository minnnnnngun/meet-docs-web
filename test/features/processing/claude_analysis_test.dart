import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meet_docs_web/features/processing/ai/ai_client.dart';
import 'package:meet_docs_web/features/processing/ai/claude_analysis.dart';
import 'package:meet_docs_web/features/processing/audio/audio_preparer.dart';

class _Gemini implements AiClient {
  int analyzeCalls = 0;
  @override
  Future<String> transcribe(
    AudioChunk chunk, {
    String? previousTail,
    List<String> terms = const [],
  }) async => 'gemini-transcript';

  @override
  Future<String> analyzeRaw(
    String rawText,
    List<String> sectionTitles, {
    List<String> participants = const [],
    List<String> terms = const [],
  }) async {
    analyzeCalls++;
    return 'gemini-json';
  }
}

void main() {
  late _Gemini gemini;
  setUp(() => gemini = _Gemini());

  ClaudeFirstAnalysis make(MockClient http, {bool enabled = true}) =>
      ClaudeFirstAnalysis(
        inner: gemini,
        workerUrl: 'https://worker.example',
        enabled: enabled,
        idToken: () async => 'tok',
        client: http,
      );

  test('팀원이면 Claude(중간 서버)로 정리한다', () async {
    late http.Request sent;
    final ai = make(
      MockClient((r) async {
        sent = r;
        return http.Response(jsonEncode({'text': 'claude-json'}), 200);
      }),
    );
    final out = await ai.analyzeRaw(
      '회의 원문',
      const [],
      participants: const ['홍길동'],
      terms: const ['MeetDocs'],
    );
    expect(out, 'claude-json');
    expect(gemini.analyzeCalls, 0);
    expect(sent.headers['Authorization'], 'Bearer tok');
    final prompt = jsonDecode(sent.body)['prompt'] as String;
    expect(
      prompt,
      allOf(contains('회의 원문'), contains('홍길동'), contains('MeetDocs')),
    );
  });

  test('Claude가 실패하면 Gemini로 정리한다', () async {
    final ai = make(MockClient((_) async => http.Response('{}', 502)));
    expect(await ai.analyzeRaw('원문', const []), 'gemini-json');
    expect(gemini.analyzeCalls, 1);
  });

  test('연결이 안 되어도 Gemini로 정리한다', () async {
    final ai = make(
      MockClient((_) async => throw http.ClientException('offline')),
    );
    expect(await ai.analyzeRaw('원문', const []), 'gemini-json');
  });

  test('팀원이 아니면(체험 사용자) Claude를 부르지 않는다', () async {
    var called = false;
    final ai = make(
      MockClient((_) async {
        called = true;
        return http.Response('{}', 200);
      }),
      enabled: false,
    );
    expect(await ai.analyzeRaw('원문', const []), 'gemini-json');
    expect(called, isFalse);
  });

  test('받아쓰기는 그대로 Gemini가 한다', () async {
    final ai = make(MockClient((_) async => http.Response('{}', 200)));
    expect(
      await ai.transcribe(AudioChunk(Uint8List(1), 'audio/wav')),
      'gemini-transcript',
    );
  });
}
