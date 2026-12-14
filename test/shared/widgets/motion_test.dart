import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/shared/widgets/motion.dart';

Widget _app(Widget child, {bool reduce = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: Scaffold(body: child),
  ),
);

double _opacity(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find.descendant(
        of: find.byType(FadeSlideIn),
        matching: find.byType(FadeTransition),
      ),
    )
    .opacity
    .value;

void main() {
  testWidgets('FadeSlideIn: 처음엔 투명하고 끝나면 보인다', (tester) async {
    await tester.pumpWidget(_app(const FadeSlideIn(index: 2, child: Text('hi'))));
    expect(_opacity(tester), 0);
    await tester.pumpAndSettle();
    expect(_opacity(tester), 1);
  });

  testWidgets('FadeSlideIn: 동작 줄이기 설정이면 바로 보인다', (tester) async {
    await tester.pumpWidget(
      _app(const FadeSlideIn(child: Text('hi')), reduce: true),
    );
    expect(
      find.descendant(
        of: find.byType(FadeSlideIn),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
    expect(find.text('hi'), findsOneWidget);
  });

  testWidgets('CountUp: 0에서 시작해 값에 도착한다', (tester) async {
    await tester.pumpWidget(_app(const CountUp(value: 12)));
    expect(find.text('0'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('12'), findsOneWidget);
  });

  testWidgets('Skeleton: 동작 줄이기면 반짝임 없이 정지', (tester) async {
    await tester.pumpWidget(
      _app(const SkeletonRows(count: 3), reduce: true),
    );
    expect(find.byType(SkeletonBox), findsWidgets);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Skeleton: 기본은 반짝이고, 화면 낭독기에 불러오는 중이라고 알린다',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(const SkeletonRows(count: 2)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    expect(find.bySemanticsLabel('불러오는 중'), findsOneWidget);
    handle.dispose();
  });
}
