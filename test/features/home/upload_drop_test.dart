import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:meet_docs_web/core/theme/workspace_theme.dart';
import 'package:meet_docs_web/core/utils/file_drop.dart';
import 'package:meet_docs_web/core/utils/picked_file.dart';
import 'package:meet_docs_web/features/auth/provider/auth_provider.dart';
import 'package:meet_docs_web/features/home/view/home_screen.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/meeting/provider/meeting_provider.dart';
import 'package:meet_docs_web/features/template/model/template_model.dart';
import 'package:meet_docs_web/features/template/provider/template_provider.dart';
import 'package:meet_docs_web/features/todo/model/todo_entry.dart';
import 'package:meet_docs_web/shared/widgets/rising_arrows.dart';
import 'package:meet_docs_web/shared/widgets/todo_check.dart';

class _FakeDrop implements FileDropTarget {
  final hover = StreamController<bool>.broadcast();
  final drop = StreamController<PickedFile>.broadcast();
  bool disposed = false;
  @override
  Stream<bool> get hovering => hover.stream;
  @override
  Stream<PickedFile> get drops => drop.stream;
  @override
  void dispose() => disposed = true;
}

void main() {
  late _FakeDrop fake;

  Future<void> pumpHome(
    WidgetTester tester, {
    List<Template> templates = const <Template>[],
    List<TodoEntry> todos = const <TodoEntry>[],
  }) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    fake = _FakeDrop();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fileDropProvider.overrideWithValue(fake),
          meetingsWithAgendaProvider.overrideWith(
            (ref) => Stream.value(const <Meeting>[]),
          ),
          todosProvider.overrideWith((ref) => Stream.value(todos)),
          templatesProvider.overrideWith((ref) => Stream.value(templates)),
          guestRemainingProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: MaterialApp.router(
          theme: workspaceTheme(),
          routerConfig: GoRouter(
            routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('파일을 끌어오면 업로드 칸이 "놓으세요"로 바뀌고 화살표가 움직인다', (tester) async {
    await pumpHome(tester);
    expect(find.text('여기에 놓으면 바로 시작해요'), findsNothing);
    fake.hover.add(true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('여기에 놓으면 바로 시작해요'), findsOneWidget);
    expect(
      tester.widget<RisingArrows>(find.byType(RisingArrows)).active,
      isTrue,
    );
    fake.hover.add(false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('여기에 놓으면 바로 시작해요'), findsNothing);
  });

  testWidgets('지원하지 않는 파일을 놓으면 안내하고 시작하지 않는다', (tester) async {
    await pumpHome(tester);
    fake.drop.add(PickedFile(Uint8List.fromList([1]), 'memo.txt'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('지원하지 않는 파일 형식입니다'), findsOneWidget);
    expect(find.text('제목 정하기'), findsNothing);
  });

  testWidgets('음성 파일을 놓으면 바로 제목 정하기 창이 뜬다', (tester) async {
    await pumpHome(tester);
    fake.drop.add(PickedFile(Uint8List.fromList([1, 2]), '주간 회의.mp3'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('제목 정하기'), findsOneWidget);
    expect(find.widgetWithText(TextField, '주간 회의'), findsOneWidget);
  });

  testWidgets('양식 메뉴는 버튼 아래로 열리고 버튼을 가리지 않는다', (tester) async {
    await pumpHome(
      tester,
      templates: [Template(id: 't1', name: '회의록 · 김정욱 외 10명')],
    );
    final button = find.byKey(const ValueKey('template-picker'));
    final buttonBox = tester.getRect(button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    final custom = find.text('회의록 · 김정욱 외 10명').last;
    final menuTop = tester
        .getRect(find.byKey(const ValueKey('template-menu-')))
        .top;
    expect(menuTop, greaterThanOrEqualTo(buttonBox.bottom));
    // 고른 양식에는 체크가 붙는다.
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    await tester.tap(custom);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: button, matching: find.text('회의록 · 김정욱 외 10명')),
      findsOneWidget,
    );
  });

  testWidgets('홈의 할 일은 안 한 일 3개만 한 줄씩 보여 주고 나머지는 링크로', (tester) async {
    TodoEntry t(String text, {bool checked = false}) => TodoEntry(
      meetingId: 'm',
      meetingTitle: '주간 회의',
      meetingCreatedAt: DateTime(2026, 12, 14),
      agendaItemId: 'a',
      agenda: '배포 일정',
      index: text.hashCode,
      text: text,
      checked: checked,
    );
    await pumpHome(
      tester,
      todos: [
        t('할 일 1'),
        t('할 일 2'),
        t('할 일 3'),
        t('할 일 4'),
        t('할 일 5'),
        t('끝난 일', checked: true),
      ],
    );
    expect(find.text('할 일 3'), findsOneWidget);
    expect(find.text('할 일 4'), findsNothing);
    expect(find.text('끝난 일'), findsNothing);
    expect(find.text('남은 할 일 2개 더 보기'), findsOneWidget);
    // 한 줄짜리 행: 할 일 텍스트는 한 줄로 자른다.
    final text = tester.widget<Text>(
      find
          .descendant(
            of: find.byType(StrikeText).first,
            matching: find.byType(Text),
          )
          .first,
    );
    expect(text.maxLines, 1);
  });
}
