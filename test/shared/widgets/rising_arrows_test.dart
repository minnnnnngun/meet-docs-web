import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/shared/widgets/rising_arrows.dart';

Widget _app(Widget child, {bool reduce = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: Scaffold(body: Center(child: child)),
  ),
);

double _y(WidgetTester tester) => tester
    .widget<Transform>(find.byKey(const ValueKey('arrow-0')))
    .transform
    .getTranslation()
    .y;

void main() {
  testWidgets('켜져 있으면 화살표가 위로 올라간다', (tester) async {
    await tester.pumpWidget(_app(const RisingArrows(size: 120, active: true)));
    final y0 = _y(tester);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_y(tester), lessThan(y0));
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('꺼져 있거나 동작 줄이기면 가운데에 멈춰 있다', (tester) async {
    await tester.pumpWidget(_app(const RisingArrows(size: 120, active: false)));
    final y0 = _y(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(_y(tester), y0);
    await tester.pumpWidget(
      _app(const RisingArrows(size: 120, active: true), reduce: true),
    );
    final y1 = _y(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(_y(tester), y1);
  });
}
