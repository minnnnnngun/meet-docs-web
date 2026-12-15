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

  Future<void> pumpHome(WidgetTester tester) async {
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
          todosProvider.overrideWith(
            (ref) => Stream.value(const <TodoEntry>[]),
          ),
          templatesProvider.overrideWith(
            (ref) => Stream.value(const <Template>[]),
          ),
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
}
