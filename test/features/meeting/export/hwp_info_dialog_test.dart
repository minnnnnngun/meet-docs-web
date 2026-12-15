import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/export/hwp_info_dialog.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';

void main() {
  testWidgets('저장된 값을 미리 채우고 입력한 값을 돌려준다', (tester) async {
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    HwpInfo? result;
    final m = Meeting(
      id: 'm',
      title: 't',
      status: MeetingStatus.completed,
      createdAt: DateTime(2026),
      participants: '홍길동,김철수',
      place: '3층',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await askHwpInfo(context, m),
            child: const Text('열기'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    expect(find.text('3층'), findsOneWidget);
    expect(find.text('홍길동, 김철수'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('hwp-info-진행자')), '홍길동');
    await tester.tap(find.text('내려받기'));
    await tester.pumpAndSettle();
    expect(result, (
      place: '3층',
      host: '홍길동',
      recorder: '',
      participants: '홍길동, 김철수',
    ));
  });
}
