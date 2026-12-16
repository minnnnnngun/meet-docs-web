// v3 (2026-12-16): 스트리밍(NDJSON)으로 받기와 스트림 오류 시 Gemini 폴백 테스트를 더했다.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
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
    void Function(String text)? onPartial,
    void Function(String engine)? onEngine,
    bool firstPart = false,
    List<AgendaItem> earlier = const [],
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

  test('글이 생기는 대로 받아 onPartial로 알리고, 끝나면 전체 글을 쓴다', () async {
    late Map<String, dynamic> body;
    final ai = make(
      MockClient.streaming((req, bodyStream) async {
        body =
            jsonDecode(await utf8.decodeStream(bodyStream))
                as Map<String, dynamic>;
        final lines = [
          {'t': '[{"agenda"'},
          {'reset': true},
          {'t': '[{"agenda":"a"}'},
          {'t': ']'},
          {'done': true, 'text': '[{"agenda":"a"}]', 'speed': 'fast'},
        ].map((m) => '${jsonEncode(m)}\n');
        return http.StreamedResponse(
          Stream.fromIterable(lines.map(utf8.encode)),
          200,
          headers: {'content-type': 'application/x-ndjson; charset=utf-8'},
        );
      }),
    );
    final seen = <String>[];
    String? engine;
    final out = await ai.analyzeRaw(
      '원문',
      const [],
      onPartial: seen.add,
      onEngine: (e) => engine = e,
    );
    expect(engine, 'claude-fast');
    expect(out, '[{"agenda":"a"}]');
    expect(body['stream'], isTrue);
    expect(seen, contains(''));
    expect(gemini.analyzeCalls, 0);
  });

  test('스트림이 오류로 끝나면 Gemini로 정리한다', () async {
    final ai = make(
      MockClient.streaming(
        (req, _) async => http.StreamedResponse(
          Stream.value(utf8.encode('{"error":"claude failed"}\n')),
          200,
          headers: {'content-type': 'application/x-ndjson'},
        ),
      ),
    );
    expect(await ai.analyzeRaw('원문', const []), 'gemini-json');
  });
}
