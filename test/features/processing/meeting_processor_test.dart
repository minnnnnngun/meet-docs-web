import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/data/meeting_repository.dart';
import 'package:meet_docs_web/features/processing/ai/ai_client.dart';
import 'package:meet_docs_web/features/processing/ai/errors.dart';
import 'package:meet_docs_web/features/processing/audio/audio_preparer.dart';
import 'package:meet_docs_web/features/processing/meeting_processor.dart';

class FakePreparer implements AudioPreparer {
  FakePreparer(this.result, {this.error});
  final PreparedAudio result;
  final Object? error;
  @override
  Future<PreparedAudio> prepare(Uint8List bytes, String fileName) async {
    if (error != null) throw error!;
    return result;
  }
}

/// 조각 i의 받아쓰기 결과는 'T{i}'. failures에 넣은 예외를 차례로 먼저 던진다.
class FakeAi implements AiClient {
  FakeAi({this.analysis = '[{"agenda": "예산", "actionItems": ["견적"]}]'});
  String analysis;
  final List<Object> transcribeFailures = [];
  final List<String?> tails = [];
  List<String>? lastParticipants;
  int transcribeCalls = 0;
  final Map<Uint8List, int> _index = {};

  @override
  Future<String> transcribe(AudioChunk chunk, {String? previousTail}) async {
    transcribeCalls++;
    if (transcribeFailures.isNotEmpty) throw transcribeFailures.removeAt(0);
    tails.add(previousTail);
    return 'T${_index[chunk.bytes]}';
  }

  @override
  Future<String> analyzeRaw(
    String rawText,
    List<String> sectionTitles, {
    List<String> participants = const [],
  }) async {
    lastParticipants = participants;
    return analysis;
  }
}

void main() {
  late FakeFirebaseFirestore db;
  late MeetingRepository repo;
  late FakeAi ai;
  final progressLog = <Object?>[];

  PreparedAudio chunks(int n) {
    final list = [
      for (var i = 0; i < n; i++)
        AudioChunk(Uint8List.fromList([i]), 'audio/wav'),
    ];
    for (final (i, c) in list.indexed) {
      ai._index[c.bytes] = i;
    }
    return PreparedAudio(list, durationSec: 900);
  }

  setUp(() async {
    db = FakeFirebaseFirestore();
    repo = MeetingRepository(db, () => 'member@example.com');
    ai = FakeAi();
    progressLog.clear();
  });

  Future<String> newMeeting() async {
    final id = await repo.create(
      title: '회의',
      audioFileName: 'a.mp3',
      sectionTitles: const [],
    );
    db.doc('meetings/$id').snapshots().listen((s) {
      final p = s.data()?['progress'];
      if (p != null && !progressLog.contains(p.toString())) {
        progressLog.add(p.toString());
      }
    });
    return id;
  }

  Future<Map<String, dynamic>> meeting(String id) async =>
      (await db.doc('meetings/$id').get()).data()!;

  MeetingProcessor processor(PreparedAudio audio, {Object? prepareError}) =>
      MeetingProcessor(
        repo,
        FakePreparer(audio, error: prepareError),
        ai,
        retryDelay: Duration.zero,
      );

  test('조각 3개: 진행률을 갱신하고 원문을 이어 붙인 뒤 완료한다', () async {
    final id = await newMeeting();
    await processor(
      chunks(3),
    ).processAudio(id, Uint8List(1), 'a.mp3', const []);
    await pumpEventQueue();

    final d = await meeting(id);
    expect(d['status'], 'completed');
    expect(d['rawText'], 'T0\nT1\nT2');
    expect(d['durationSec'], 900);
    expect(
      progressLog,
      containsAllInOrder([
        {'done': 0, 'total': 3}.toString(),
        {'done': 1, 'total': 3}.toString(),
        {'done': 2, 'total': 3}.toString(),
        {'done': 3, 'total': 3}.toString(),
      ]),
    );
    final items = await db.collection('meetings/$id/agendaItems').get();
    expect(items.docs.single['agenda'], '예산');
  });

  test('다음 조각에 앞 결과의 마지막 500자를 넘긴다', () async {
    final id = await newMeeting();
    final audio = chunks(2);
    final long = 'ㄱ' * 600;
    ai.analysis = '[{"agenda": "x"}]';
    final custom = _TailAi(long);
    await MeetingProcessor(
      repo,
      FakePreparer(audio),
      custom,
      retryDelay: Duration.zero,
    ).processAudio(id, Uint8List(1), 'a.mp3', const []);

    expect(custom.tails, [null, 'ㄱ' * 500]);
  });

  test('조각 하나가 한 번 실패해도 다시 시도해 완료한다', () async {
    final id = await newMeeting();
    ai.transcribeFailures.add(Exception('일시 오류'));
    await processor(
      chunks(2),
    ).processAudio(id, Uint8List(1), 'a.mp3', const []);

    expect((await meeting(id))['status'], 'completed');
    expect(ai.transcribeCalls, 3);
  });

  test('한도 초과가 두 번 연속이면 사용 한도 문구로 실패한다', () async {
    final id = await newMeeting();
    ai.transcribeFailures
      ..add(const RateLimitException())
      ..add(const RateLimitException());
    await processor(
      chunks(2),
    ).processAudio(id, Uint8List(1), 'a.mp3', const []);

    final d = await meeting(id);
    expect(d['status'], 'failed');
    expect(d['error'], 'AI 사용 한도를 넘었습니다. 잠시 후 다시 시도해 주세요');
  });

  test('정리 결과를 읽지 못하면 실패하되 원문은 남긴다', () async {
    final id = await newMeeting();
    ai.analysis = '이건 JSON이 아님';
    await processor(
      chunks(1),
    ).processAudio(id, Uint8List(1), 'a.mp3', const []);

    final d = await meeting(id);
    expect(d['status'], 'failed');
    expect(d['error'], 'AI 정리 결과를 읽지 못했습니다');
    expect(d['rawText'], 'T0');
  });

  test('2시간 넘는 음성은 그 문구로 실패한다', () async {
    final id = await newMeeting();
    await processor(
      chunks(0),
      prepareError: const AudioTooLongException(),
    ).processAudio(id, Uint8List(1), 'a.mp3', const []);

    final d = await meeting(id);
    expect(d['status'], 'failed');
    expect(d['error'], '2시간 이하의 음성만 처리할 수 있습니다');
  });

  test('알 수 없는 오류는 일반 문구로 실패한다', () async {
    final id = await newMeeting();
    await processor(
      chunks(0),
      prepareError: StateError('boom'),
    ).processAudio(id, Uint8List(1), 'a.mp3', const []);

    expect((await meeting(id))['error'], '처리 중 오류가 발생했습니다. 다시 시도해 주세요');
  });

  test('재분석은 받아쓰기 없이 원문을 고치고 안건을 바꾼다', () async {
    final id = await newMeeting();
    await processor(
      chunks(1),
    ).processAudio(id, Uint8List(1), 'a.mp3', const []);
    ai.analysis = '[{"agenda": "새 안건"}]';
    final calls = ai.transcribeCalls;

    await processor(chunks(0)).reanalyze(id, '고친 원문', const []);

    final d = await meeting(id);
    expect(ai.transcribeCalls, calls);
    expect(d['rawText'], '고친 원문');
    expect(d['status'], 'completed');
    final items = await db.collection('meetings/$id/agendaItems').get();
    expect(items.docs.single['agenda'], '새 안건');
  });

  test('참석자를 안건 정리에 넘긴다', () async {
    final id = await newMeeting();
    await MeetingProcessor(
      repo,
      FakePreparer(chunks(1)),
      ai,
      retryDelay: Duration.zero,
    ).processAudio(
      id,
      Uint8List(1),
      'a.mp3',
      const [],
      participants: const ['홍길동'],
    );
    expect(ai.lastParticipants, ['홍길동']);
  });

  test('다시 정리할 때도 참석자를 넘긴다', () async {
    final id = await newMeeting();
    await MeetingProcessor(
      repo,
      FakePreparer(chunks(1)),
      ai,
      retryDelay: Duration.zero,
    ).reanalyze(id, '원문', const [], participants: const ['김철수']);
    expect(ai.lastParticipants, ['김철수']);
  });
}

class _TailAi implements AiClient {
  _TailAi(this.text);
  final String text;
  final List<String?> tails = [];
  @override
  Future<String> transcribe(AudioChunk chunk, {String? previousTail}) async {
    tails.add(previousTail);
    return text;
  }

  @override
  Future<String> analyzeRaw(
    String rawText,
    List<String> sectionTitles, {
    List<String> participants = const [],
  }) async => '[{"agenda": "x"}]';
}
