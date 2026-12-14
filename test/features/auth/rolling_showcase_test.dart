import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/auth/view/rolling_showcase.dart';

Widget _app({bool reduce = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(size: const Size(800, 900), disableAnimations: reduce),
    child: const Scaffold(
      body: SizedBox(
        width: 700,
        height: 900,
        child: RollingShowcase(
          images: ['a.webp', 'b.webp', 'c.webp', 'd.webp'],
        ),
      ),
    ),
  ),
);

double _dy(WidgetTester tester, int column) => tester
    .widget<Transform>(find.byKey(ValueKey('roll-$column')))
    .transform
    .getTranslation()
    .y;

void main() {
  testWidgets('두 줄이 서로 반대 방향으로 계속 흐른다', (tester) async {
    await tester.pumpWidget(_app());
    final a0 = _dy(tester, 0), b0 = _dy(tester, 1);
    await tester.pump(const Duration(seconds: 2));
    final a1 = _dy(tester, 0), b1 = _dy(tester, 1);
    expect(a1, lessThan(a0)); // 위로
    expect(b1, greaterThan(b0)); // 아래로
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('끝까지 가면 끊김 없이 처음으로 이어진다(그림을 두 번 깐다)', (tester) async {
    await tester.pumpWidget(_app());
    // 줄마다 그림 2장 × 2벌
    expect(find.byType(Image), findsNWidgets(8));
  });

  testWidgets('동작 줄이기면 멈춰 있다', (tester) async {
    await tester.pumpWidget(_app(reduce: true));
    final a0 = _dy(tester, 0);
    await tester.pump(const Duration(seconds: 2));
    expect(_dy(tester, 0), a0);
  });
}
