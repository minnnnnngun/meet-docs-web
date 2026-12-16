// v5 (2026-12-16): 다른 탭이 남긴 미리보기(회의 문서)를 보여 주는 테스트를 더했다.
// v3 (2026-12-16): Claude가 쓴 안건을 처리 화면에 나오는 대로 보여 주는 테스트를 더했다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/meeting/provider/meeting_provider.dart';
import 'package:meet_docs_web/features/meeting/view/result_screen.dart';
import 'package:meet_docs_web/core/utils/clock_provider.dart';
import 'package:meet_docs_web/features/processing/processing_provider.dart';
import 'package:meet_docs_web/shared/widgets/rising_arrows.dart';

Meeting _meeting(
  MeetingStatus status, {
  Progress? progress,
  String? error,
  String? rawText,
  Duration age = Duration.zero,
  List<AgendaItem> previewItems = const [],
  String? previewDrafting,
}) => Meeting(
  rawText: rawText,
  previewItems: previewItems,
  previewDrafting: previewDrafting,
  id: 'm1',
  title: '주간 회의',
  status: status,
  progress: progress,
  error: error,
  createdAt: DateTime.now().subtract(age),
  updatedAt: DateTime.now().subtract(age),
);

class _IdleProcessing extends ProcessingNotifier {
  @override
  Set<String> build() => const {};
}

Future<void> _pump(
  WidgetTester tester,
  Meeting m, {
  Stream<DateTime>? clock,
  bool cachedAudio = false,
}) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final router = GoRouter(
    initialLocation: '/result/m1',
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Text('홈')),
      GoRoute(
        path: '/result/:id',
        builder: (_, s) => ResultScreen(meetingId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/detail/:id', builder: (_, _) => const Text('상세')),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        meetingDetailProvider('m1').overrideWith((ref) => Stream.value(m)),
        processingProvider.overrideWith(_IdleProcessing.new),
        hasCachedAudioProvider('m1').overrideWith((ref) async => cachedAudio),
        if (clock != null) clockProvider.overrideWith((ref) => clock),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('받아쓰기 중: 가운데에 올라가는 화살표와 진행 막대', (tester) async {
    await _pump(
      tester,
      _meeting(MeetingStatus.transcribing, progress: (done: 2, total: 5)),
    );
    final arrows = tester.widget<RisingArrows>(find.byType(RisingArrows));
    expect(arrows.active, isTrue);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, closeTo(0.4 * 0.8, 0.001));
  });

  testWidgets('변환 화면은 화면 세로 가운데쯤에 놓인다', (tester) async {
    await _pump(tester, _meeting(MeetingStatus.transcribing));
    final screenMid = tester.view.physicalSize.height / 2;
    final title = tester.getCenter(find.text('회의록을 만들고 있어요'));
    expect((title.dy - screenMid).abs(), lessThan(90));
  });

  testWidgets('AI 정리 중: 반짝이는 AI 표시로 바뀌고 막대는 끝 쪽', (tester) async {
    await _pump(tester, _meeting(MeetingStatus.analyzing));
    expect(find.byType(RisingArrows), findsNothing);
    expect(find.byKey(const ValueKey('ai-sparkle')), findsOneWidget);
    expect(find.text('AI가 회의록을 정리하고 있어요'), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, isNull);
  });

  testWidgets('받아쓰기 중이면 진행 조각 수를 보여 준다', (tester) async {
    await _pump(
      tester,
      _meeting(MeetingStatus.transcribing, progress: (done: 2, total: 5)),
    );
    expect(find.textContaining('음성 변환 중 (2/5)'), findsOneWidget);
  });

  testWidgets('정리 중이면 AI 정리 중', (tester) async {
    await _pump(tester, _meeting(MeetingStatus.analyzing));
    expect(find.textContaining('AI 정리 중'), findsOneWidget);
  });

  testWidgets('완료되면 회의록 보기 버튼', (tester) async {
    await _pump(tester, _meeting(MeetingStatus.completed));
    expect(find.text('회의록 보기'), findsOneWidget);
    expect(find.text('Markdown'), findsOneWidget);
    expect(find.text('PDF'), findsOneWidget);
  });

  testWidgets('실패 화면: 가운데에 X가 그려지는 표시', (tester) async {
    await _pump(tester, _meeting(MeetingStatus.failed, error: '오류'));
    final mark = find.byKey(const ValueKey('error-x'));
    expect(mark, findsOneWidget);
    final screenMid = tester.view.physicalSize.height / 2;
    final title = tester.getCenter(find.text('처리 중 오류가 발생했어요'));
    expect((title.dy - screenMid).abs(), lessThan(90));
    // X는 0에서 시작해 끝까지 그려진다.
    final start = tester.widget<CustomPaint>(mark).painter as dynamic;
    expect(start.progress, lessThan(0.5));
    await tester.pump(const Duration(seconds: 2));
    final end = tester.widget<CustomPaint>(mark).painter as dynamic;
    expect(end.progress, 1.0);
  });

  testWidgets('실패하면 오류 문구', (tester) async {
    await _pump(
      tester,
      _meeting(MeetingStatus.failed, error: 'AI 정리 결과를 읽지 못했습니다'),
    );
    expect(find.textContaining('AI 정리 결과를 읽지 못했습니다'), findsOneWidget);
  });

  testWidgets('이 탭에서 처리 중이 아닌데 11분 동안 갱신이 없으면 중단 안내', (tester) async {
    await _pump(
      tester,
      _meeting(MeetingStatus.transcribing, age: const Duration(minutes: 11)),
    );
    expect(
      find.textContaining('처리가 중단되었습니다. 음성 파일을 다시 올려 주세요'),
      findsOneWidget,
    );
  });

  testWidgets('화면을 보는 동안 10분이 지나면 중단 안내로 바뀐다', (tester) async {
    final clock = StreamController<DateTime>();
    addTearDown(clock.close);
    await _pump(
      tester,
      _meeting(MeetingStatus.transcribing, age: const Duration(minutes: 9)),
      clock: clock.stream,
    );
    expect(find.textContaining('처리가 중단되었습니다'), findsNothing);

    clock.add(DateTime.now().add(const Duration(minutes: 2)));
    await tester.pump();
    await tester.pump();
    expect(find.text('처리가 중단되었습니다'), findsOneWidget);
  });

  testWidgets('원문이 있는 채로 중단되면 원문으로 다시 정리할 수 있다', (tester) async {
    await _pump(
      tester,
      _meeting(
        MeetingStatus.analyzing,
        rawText: '원문',
        age: const Duration(minutes: 11),
      ),
    );
    expect(find.text('원문으로 다시 정리'), findsOneWidget);
  });

  testWidgets('이 브라우저에 음성이 남아 있으면 다시 올리지 않고 재처리할 수 있다', (tester) async {
    await _pump(
      tester,
      _meeting(MeetingStatus.failed, error: '오류'),
      cachedAudio: true,
    );
    await tester.pump();
    expect(find.text('음성으로 다시 처리'), findsOneWidget);
  });

  testWidgets('음성이 없으면 재처리 버튼이 없다', (tester) async {
    await _pump(tester, _meeting(MeetingStatus.failed, error: '오류'));
    await tester.pump();
    expect(find.text('음성으로 다시 처리'), findsNothing);
  });

  testWidgets('AI 정리 중: Claude가 쓴 안건을 나오는 대로 보여 준다', (tester) async {
    await _pump(tester, _meeting(MeetingStatus.analyzing));
    expect(find.byKey(const ValueKey('analysis-preview')), findsNothing);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ResultScreen)),
    );
    container
        .read(analysisPreviewProvider.notifier)
        .set(
          'm1',
          '[{"agenda":"배포 일정","content":"금요일에 배포한다","decision":"금요일"},'
              '{"agenda":"디자인","content":"색',
        );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('배포 일정'), findsOneWidget);
    expect(find.text('금요일에 배포한다'), findsOneWidget);
    expect(find.text('디자인 정리 중'), findsOneWidget);
  });

  testWidgets('이 탭에서 처리하지 않아도 회의 문서에 남은 미리보기를 보여 준다', (tester) async {
    await _pump(
      tester,
      _meeting(
        MeetingStatus.transcribing,
        progress: (done: 6, total: 12),
        previewItems: [AgendaItem(agenda: '예산', order: 0, content: '요약')],
        previewDrafting: '일정',
      ),
    );
    expect(find.text('지금까지 정리된 안건'), findsOneWidget);
    expect(find.text('예산'), findsOneWidget);
    expect(find.textContaining('일정'), findsWidgets);
  });

  testWidgets('미리보기가 없으면 안건 칸을 보여 주지 않는다', (tester) async {
    await _pump(tester, _meeting(MeetingStatus.analyzing));
    expect(find.text('지금까지 정리된 안건'), findsNothing);
  });
}
