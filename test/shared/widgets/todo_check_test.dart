import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/shared/widgets/todo_check.dart';

Widget _app(Widget child, {bool reduce = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: Scaffold(body: child),
  ),
);

double _progress(WidgetTester tester) =>
    (tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.byType(StrikeText),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .foregroundPainter!
            as StrikePainter)
        .progress;

void main() {
  testWidgets('StrikeText: 체크하면 취소선이 왼쪽부터 그어진다', (tester) async {
    await tester.pumpWidget(_app(const StrikeText('보고서', struck: false)));
    expect(_progress(tester), 0);

    await tester.pumpWidget(_app(const StrikeText('보고서', struck: true)));
    await tester.pump(const Duration(milliseconds: 120));
    expect(_progress(tester), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(_progress(tester), 1);
  });

  testWidgets('StrikeText: 줄을 그을 때도 화면 글꼴 설정(DefaultTextStyle)을 그대로 쓴다', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DefaultTextStyle(
            style: const TextStyle(fontSize: 30, letterSpacing: 4),
            child: const StrikeText('롤백 절차 문서 작성', struck: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final painter =
        tester
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.byType(StrikeText),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .foregroundPainter!
            as StrikePainter;
    expect(painter.style.fontSize, 30);
    expect(painter.style.letterSpacing, 4);
  });

  testWidgets('StrikeText: 동작 줄이기면 바로 그어진다', (tester) async {
    await tester.pumpWidget(
      _app(const StrikeText('보고서', struck: true), reduce: true),
    );
    expect(_progress(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('StrikePainter: 진행만큼 줄 길이가 늘어난다', (tester) async {
    const style = TextStyle(fontSize: 14);
    final half = StrikePainter(
      text: '보고서 작성',
      style: style,
      color: Colors.black,
      progress: 0.5,
      textDirection: TextDirection.ltr,
    );
    final full = StrikePainter(
      text: '보고서 작성',
      style: style,
      color: Colors.black,
      progress: 1,
      textDirection: TextDirection.ltr,
    );
    const size = Size(400, 20);
    expect(half.lineLength(size), closeTo(full.lineLength(size) / 2, 0.5));
    expect(full.lineLength(size), greaterThan(0));
  });

  testWidgets('CheckPop: 체크될 때만 톡 튀었다 돌아온다', (tester) async {
    await tester.pumpWidget(
      _app(const CheckPop(checked: false, child: Text('c'))),
    );
    await tester.pumpWidget(
      _app(const CheckPop(checked: true, child: Text('c'))),
    );
    await tester.pump(const Duration(milliseconds: 90));
    final scale = tester
        .widget<ScaleTransition>(
          find.descendant(
            of: find.byType(CheckPop),
            matching: find.byType(ScaleTransition),
          ),
        )
        .scale
        .value;
    expect(scale, greaterThan(1));
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      _app(const CheckPop(checked: false, child: Text('c'))),
    );
    expect(tester.hasRunningAnimations, isFalse);
  });

  group('CheckAndLeave', () {
    Widget row(List<bool> commits, {bool reduce = false}) => _app(
      CheckAndLeave(
        checked: false,
        onCommit: (v) async => commits.add(v),
        builder: (context, shown, onChanged) => Row(
          children: [
            Checkbox(value: shown, onChanged: onChanged),
            Expanded(child: StrikeText('보고서', struck: shown)),
          ],
        ),
      ),
      reduce: reduce,
    );

    double sizeFactor(WidgetTester tester) => tester
        .widget<SizeTransition>(
          find.descendant(
            of: find.byType(CheckAndLeave),
            matching: find.byType(SizeTransition),
          ),
        )
        .sizeFactor
        .value;

    testWidgets('체크 → 줄 긋기 → 줄어들며 사라짐 → 그다음 저장', (tester) async {
      final commits = <bool>[];
      await tester.pumpWidget(row(commits));
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
      expect(commits, isEmpty);

      await tester.pump(const Duration(milliseconds: 200));
      expect(_progress(tester), inExclusiveRange(0, 1));
      expect(sizeFactor(tester), 1);
      expect(commits, isEmpty);

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));
      expect(sizeFactor(tester), lessThan(1));
      expect(commits, isEmpty);

      await tester.pumpAndSettle();
      expect(commits, [true]);
    });

    testWidgets('동작 줄이기면 바로 저장', (tester) async {
      final commits = <bool>[];
      await tester.pumpWidget(row(commits, reduce: true));
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      expect(commits, [true]);
    });

    testWidgets('저장이 끝나도 목록이 아직 안 바뀌었으면 다시 나타나지 않는다(깜빡임 방지)', (tester) async {
      final commits = <bool>[];
      await tester.pumpWidget(row(commits));
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      expect(commits, [true]);
      // 부모는 아직 checked: false를 주고 있다(목록 갱신 전).
      await tester.pump(const Duration(milliseconds: 500));
      expect(sizeFactor(tester), 0);
    });

    testWidgets('저장 후 같은 할 일이 체크된 채로 남으면(홈 목록) 다시 펼쳐진다', (tester) async {
      final commits = <bool>[];
      var checked = false;
      late StateSetter setOuter;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, set) {
              setOuter = set;
              return CheckAndLeave(
                checked: checked,
                onCommit: (v) async => commits.add(v),
                builder: (context, shown, onChanged) =>
                    Checkbox(value: shown, onChanged: onChanged),
              );
            },
          ),
        ),
      );
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      expect(sizeFactor(tester), 0);
      setOuter(() => checked = true);
      await tester.pumpAndSettle();
      expect(sizeFactor(tester), 1);
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    });

    testWidgets('저장이 실패해 목록이 끝내 안 바뀌면 잠시 뒤 원래대로 돌아온다', (tester) async {
      final commits = <bool>[];
      await tester.pumpWidget(row(commits));
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(sizeFactor(tester), 1);
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    });
  });
}
