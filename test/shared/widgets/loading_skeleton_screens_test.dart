import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/theme/workspace_theme.dart';
import 'package:meet_docs_web/features/auth/provider/auth_provider.dart';
import 'package:meet_docs_web/features/history/view/history_screen.dart';
import 'package:meet_docs_web/features/home/view/home_screen.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/meeting/provider/meeting_provider.dart';
import 'package:meet_docs_web/features/meeting/view/detail_screen.dart';
import 'package:meet_docs_web/features/template/model/template_model.dart';
import 'package:meet_docs_web/features/template/provider/template_provider.dart';
import 'package:meet_docs_web/features/todo/model/todo_entry.dart';
import 'package:meet_docs_web/features/todo/view/todo_screen.dart';
import 'package:meet_docs_web/shared/widgets/motion.dart';

/// 값을 끝내 주지 않는 스트림(계속 불러오는 중).
Stream<T> _never<T>() => StreamController<T>().stream;

Widget _app(Widget home) => ProviderScope(
  overrides: [
    meetingsWithAgendaProvider.overrideWith((ref) => _never<List<Meeting>>()),
    todosProvider.overrideWith((ref) => _never<List<TodoEntry>>()),
    templatesProvider.overrideWith((ref) => _never<List<Template>>()),
    meetingDetailProvider.overrideWith((ref, id) => _never<Meeting>()),
    guestRemainingProvider.overrideWith((ref) => _never<int?>()),
  ],
  child: MaterialApp(theme: workspaceTheme(), home: home),
);

void main() {
  testWidgets('홈: 불러오는 동안 숫자·할 일·회의록 자리에 스켈레톤', (tester) async {
    await tester.pumpWidget(_app(const HomeScreen()));
    await tester.pump();
    expect(find.byType(SkeletonNumber), findsNWidgets(4));
    // 할 일, 최근 회의록, 활동
    expect(find.byType(SkeletonRows), findsNWidgets(3));
    expect(find.text('할 일 불러오는 중'), findsNothing);
  });

  testWidgets('회의록 기록: 불러오는 동안 표 자리에 스켈레톤', (tester) async {
    await tester.pumpWidget(_app(const HistoryScreen()));
    await tester.pump();
    expect(find.byType(SkeletonRows), findsOneWidget);
  });

  testWidgets('할 일: 불러오는 동안 숫자와 목록에 스켈레톤', (tester) async {
    await tester.pumpWidget(_app(const TodoScreen()));
    await tester.pump();
    expect(find.byType(SkeletonNumber), findsNWidgets(3));
    expect(find.byType(SkeletonRows), findsOneWidget);
  });

  testWidgets('회의록 상세: 불러오는 동안 상세 스켈레톤', (tester) async {
    await tester.pumpWidget(_app(const DetailScreen(meetingId: 'x')));
    await tester.pump();
    expect(find.byType(DetailSkeleton), findsOneWidget);
  });
}
