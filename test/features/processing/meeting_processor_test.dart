import 'dart:async';
import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/data/meeting_repository.dart';
import 'package:meet_docs_web/features/processing/ai/ai_client.dart';
import 'package:meet_docs_web/features/processing/ai/errors.dart';
import 'package:meet_docs_web/features/processing/audio/audio_preparer.dart';
import 'package:meet_docs_web/features/glossary/glossary_repository.dart';
import 'package:meet_docs_web/features/processing/audio/audio_cache.dart';
import 'package:meet_docs_web/features/processing/meeting_processor.dart';
import 'package:meet_docs_web/features/processing/processing_provider.dart';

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
  List<String>? lastTranscribeTerms;
  List<String>? lastAnalyzeTerms;
  int transcribeCalls = 0;
  final Map<Uint8List, int> _index = {};

  @override
  Future<String> transcribe(
    AudioChunk chunk, {
    String? previousTail,
    List<String> terms = const [],
  }) async {
    transcribeCalls++;
    lastTranscribeTerms = terms;
    if (transcribeFailures.isNotEmpty) throw transcribeFailures.removeAt(0);
    tails.add(previousTail);
    return 'T${_index[chunk.bytes]}';
  }

  @override
  Future<String> analyzeRaw(
    String rawText,
    List<String> sectionTitles, {
    List<String> participants = const [],
    List<String> terms = const [],
  }) async {
    lastParticipants = participants;
    lastAnalyzeTerms = terms;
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
        rateLimitDelay: Duration.zero,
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
    // 동시에 끝나는 조각은 화면 갱신이 합쳐질 수 있다: 0에서 시작해 3으로 끝난다.
    expect(progressLog.first, {'done': 0, 'total': 3}.toString());
    expect(progressLog.last, {'done': 3, 'total': 3}.toString());
    final items = await db.collection('meetings/$id/agendaItems').get();
    expect(items.docs.single['agenda'], '예산');
  });

  test('조각을 최대 4개까지 동시에 받아쓰고, 원문은 조각 순서대로 잇는다', () async {
    final id = await newMeeting();
    final audio = chunks(6);
    final gate = _GateAi();
    final done = MeetingProcessor(
      repo,
      FakePreparer(audio),
      gate,
      retryDelay: Duration.zero,
    ).processAudio(id, Uint8List(1), 'a.mp3', const []);
    await pumpEventQueue();
    // 처음엔 4개가 동시에 돌고 있다.
    expect(gate.waiting.length, 4);
    // 늦게 시작한 조각부터 끝내도 순서는 유지된다.
    gate.finish(2, 'C');
    gate.finish(1, 'B');
    await pumpEventQueue();
    expect(gate.waiting.length, 4); // 빈자리에 다음 조각이 들어온다(0, 3, 4, 5)
    expect(gate.maxInFlight, 4);
    gate.finish(4, 'E');
    gate.finish(0, 'A');
    gate.finish(5, 'F');
    gate.finish(3, 'D');
    expect(await done, isTrue);
    expect((await meeting(id))['rawText'], 'A\nB\nC\nD\nE\nF');
    expect(gate.maxInFlight, 4);
  });

  test('한 조각이 끝내 실패하면 남은 조각은 새로 시작하지 않는다', () async {
    final id = await newMeeting();
    ai.transcribeFailures.add(const RateLimitException(daily: true));
    await processor(
      chunks(8),
    ).processAudio(id, Uint8List(1), 'a.mp3', const []);

    expect((await meeting(id))['status'], 'failed');
    expect(ai.transcribeCalls, lessThanOrEqualTo(4));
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

  test('분당 한도가 두 번 연속이면 1분 뒤 다시 하라는 문구로 실패한다', () async {
    final id = await newMeeting();
    ai.transcribeFailures
      ..add(const RateLimitException())
      ..add(const RateLimitException());
    await processor(
      chunks(1),
    ).processAudio(id, Uint8List(1), 'a.mp3', const []);

    final d = await meeting(id);
    expect(d['status'], 'failed');
    expect(d['error'], contains('1분'));
  });

  test('하루 한도면 다시 시도하지 않고 초기화 시각을 알려 준다', () async {
    final id = await newMeeting();
    ai.transcribeFailures.add(const RateLimitException(daily: true));
    await MeetingProcessor(
      repo,
      FakePreparer(chunks(1)),
      ai,
      retryDelay: Duration.zero,
      rateLimitDelay: Duration.zero,
      now: () => DateTime.utc(2026, 12, 14, 7, 50),
    ).processAudio(id, Uint8List(1), 'a.mp3', const []);

    final d = await meeting(id);
    expect(d['status'], 'failed');
    expect(d['error'], contains('오후 5시'));
    expect(ai.transcribeCalls, 1);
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

  test('자주 쓰는 용어를 받아쓰기와 정리에 넘긴다', () async {
    final id = await newMeeting();
    await processor(chunks(1)).processAudio(
      id,
      Uint8List(1),
      'a.mp3',
      const [],
      terms: const ['MeetDocs'],
    );
    expect(ai.lastTranscribeTerms, ['MeetDocs']);
    expect(ai.lastAnalyzeTerms, ['MeetDocs']);

    await processor(
      chunks(1),
    ).reanalyze(id, '원문', const [], terms: const ['구즉']);
    expect(ai.lastAnalyzeTerms, ['구즉']);
  });

  test('processAudio는 성공하면 true, 실패하면 false를 돌려준다', () async {
    final ok = await processor(
      chunks(1),
    ).processAudio(await newMeeting(), Uint8List(1), 'a.mp3', const []);
    expect(ok, isTrue);
    final failed = await processor(
      chunks(1),
      prepareError: Exception('x'),
    ).processAudio(await newMeeting(), Uint8List(1), 'a.mp3', const []);
    expect(failed, isFalse);
  });

  group('음성 임시 보관(다시 올리지 않고 재시도)', () {
    late MemoryAudioCache cache;
    late ProviderContainer container;

    ProviderContainer make(MeetingProcessor p) {
      final c = ProviderContainer(
        overrides: [
          meetingProcessorProvider.overrideWithValue(p),
          audioCacheProvider.overrideWithValue(cache),
          glossaryRepositoryProvider.overrideWithValue(GlossaryRepository(db)),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    setUp(() => cache = MemoryAudioCache());

    test('성공하면 보관한 음성을 지운다', () async {
      final id = await newMeeting();
      container = make(processor(chunks(1)));
      await container
          .read(processingProvider.notifier)
          .start(id, Uint8List.fromList([7]), 'a.mp3', const []);
      expect(await cache.get(id), isNull);
    });

    test('실패하면 음성을 남겨 두고, 그 음성으로 다시 처리할 수 있다', () async {
      final id = await newMeeting();
      ai.transcribeFailures
        ..add(Exception('1'))
        ..add(Exception('2'));
      container = make(processor(chunks(1)));
      final notifier = container.read(processingProvider.notifier);
      await notifier.start(id, Uint8List.fromList([7]), 'a.mp3', const []);
      expect((await meeting(id))['status'], 'failed');
      expect((await cache.get(id))?.fileName, 'a.mp3');

      final m = await repo.watch(id).first;
      expect(await notifier.retryWithCachedAudio(m), isTrue);
      final d = await meeting(id);
      expect(d['status'], 'completed');
      expect(d.containsKey('error'), isFalse);
      expect(await cache.get(id), isNull);
    });

    test('보관한 음성이 없으면 재시도하지 않는다', () async {
      final id = await newMeeting();
      container = make(processor(chunks(1)));
      final m = await repo.watch(id).first;
      expect(
        await container
            .read(processingProvider.notifier)
            .retryWithCachedAudio(m),
        isFalse,
      );
    });
  });
}

class _GateAi implements AiClient {
  final Map<int, Completer<String>> waiting = {};
  int maxInFlight = 0;

  void finish(int i, String text) => waiting.remove(i)!.complete(text);

  @override
  Future<String> transcribe(
    AudioChunk chunk, {
    String? previousTail,
    List<String> terms = const [],
  }) {
    final c = Completer<String>();
    waiting[chunk.bytes.first] = c;
    if (waiting.length > maxInFlight) maxInFlight = waiting.length;
    return c.future;
  }

  @override
  Future<String> analyzeRaw(
    String rawText,
    List<String> sectionTitles, {
    List<String> participants = const [],
    List<String> terms = const [],
  }) async => '[{"agenda": "x"}]';
}
