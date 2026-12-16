import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/processing/ai/ai_client.dart';
import 'package:meet_docs_web/features/processing/ai/errors.dart';
import 'package:meet_docs_web/features/processing/ai/fallback_transcription.dart';
import 'package:meet_docs_web/features/processing/audio/audio_preparer.dart';

class _General implements AiClient {
  final calls = <String?>[];
  List<String>? lastTerms;
  @override
  Future<String> transcribe(
    AudioChunk chunk, {
    String? previousTail,
    List<String> terms = const [],
  }) async {
    calls.add(previousTail);
    lastTerms = terms;
    return '일반 모델';
  }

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
  }) async => 'json:$rawText';
}

final _chunk = AudioChunk(Uint8List(1), 'audio/wav');

void main() {
  late _General general;
  setUp(() => general = _General());

  test('전용 모델이 되면 전용 모델 결과를 쓰고 일반 모델은 부르지 않는다', () async {
    final ai = FallbackTranscription(
      dedicated: (_) async => '전용 모델',
      general: general,
    );
    expect(await ai.transcribe(_chunk), '전용 모델');
    expect(general.calls, isEmpty);
  });

  test('전용 모델이 지원되지 않으면 일반 모델로 바꾸고 이후로는 전용 모델을 다시 부르지 않는다', () async {
    var dedicatedCalls = 0;
    final ai = FallbackTranscription(
      dedicated: (_) async {
        dedicatedCalls++;
        throw Exception('model not found');
      },
      general: general,
    );
    expect(await ai.transcribe(_chunk, previousTail: '앞'), '일반 모델');
    expect(await ai.transcribe(_chunk), '일반 모델');
    expect(dedicatedCalls, 1);
    expect(general.calls, ['앞', null]);
  });

  test('전용 모델이 한도에 걸리면 이번 조각만 일반 모델로, 다음 조각은 다시 전용 모델로', () async {
    var n = 0;
    final ai = FallbackTranscription(
      dedicated: (_) async {
        if (n++ == 0) throw const RateLimitException();
        return '전용 모델';
      },
      general: general,
    );
    expect(await ai.transcribe(_chunk), '일반 모델');
    expect(await ai.transcribe(_chunk), '전용 모델');
  });

  test('전용 모델이 빈 결과를 내면 일반 모델로 다시 받아쓴다', () async {
    final ai = FallbackTranscription(
      dedicated: (_) async => '  ',
      general: general,
    );
    expect(await ai.transcribe(_chunk), '일반 모델');
  });

  test('정리는 일반 모델이 한다', () async {
    final ai = FallbackTranscription(
      dedicated: (_) async => 'x',
      general: general,
    );
    expect(await ai.analyzeRaw('원문', const []), 'json:원문');
  });

  test('일반 모델로 넘길 때 용어도 함께 넘긴다', () async {
    final ai = FallbackTranscription(
      dedicated: (_) async => throw Exception('x'),
      general: general,
    );
    await ai.transcribe(_chunk, terms: const ['MeetDocs']);
    expect(general.lastTerms, ['MeetDocs']);
  });
}
