import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/export/berserker_hwp.dart';
import 'package:meet_docs_web/features/meeting/export/hwp_info_dialog.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/template/model/hwp_form.dart';

void main() {
  Meeting meeting({List<AgendaItem> items = const []}) => Meeting(
    id: 'm',
    title: 't',
    status: MeetingStatus.completed,
    createdAt: DateTime(2026, 12, 15, 19, 22),
    participants: '홍길동,김철수',
    place: '3층',
    hwpExtra: const {'비고': '지난 메모'},
    agendaItems: items,
  );

  test('묻는 칸: 장소·진행자·기록자·참석자와, 채울 내용이 없는 칸', () {
    final m = meeting(items: [AgendaItem(agenda: '배포', order: 0)]);
    final fields = hwpAskFields(m, const {
      '일시': HwpFieldKind.date,
      '장소': HwpFieldKind.place,
      '진행자': HwpFieldKind.host,
      '참석자': HwpFieldKind.participants,
      '안건': HwpFieldKind.agenda,
      '기타 / 알림': HwpFieldKind.notice,
      '비고': HwpFieldKind.none,
    });
    expect(
      [for (final f in fields) (f.label, f.value)],
      [
        ('장소', '3층'),
        ('진행자', ''),
        ('참석자', '홍길동, 김철수'),
        ('기타 / 알림', ''),
        ('비고', '지난 메모'),
      ],
    );
  });

  test('입력한 값은 회의 항목과 빈칸 글로 나눠 반영하고 HWP에 채운다', () {
    const kinds = {
      '일시': HwpFieldKind.date,
      '진행자': HwpFieldKind.host,
      '참석자': HwpFieldKind.participants,
      '비고': HwpFieldKind.none,
    };
    final m = applyHwpAnswers(meeting(), kinds, const {
      '진행자': '홍길동',
      '참석자': '홍길동 , 이영희,',
      '비고': '다음 주 휴강',
    });
    expect(m.host, '홍길동');
    expect(m.participantList, ['홍길동', '이영희']);
    expect(m.hwpExtra, {'비고': '다음 주 휴강'});
    expect(hwpFieldsFor(m, kinds), {
      '일시': '2026년 12월 15일 (화)',
      '진행자': '홍길동',
      '참석자': '홍길동, 이영희',
      '비고': '다음 주 휴강',
    });
  });

  testWidgets('창은 지금 값을 미리 채우고 입력한 값을 돌려준다', (tester) async {
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Map<String, String>? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await askHwpInfo(context, const [
              (label: '장소', kind: HwpFieldKind.place, value: '3층'),
              (label: '진행자', kind: HwpFieldKind.host, value: ''),
            ]),
            child: const Text('열기'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    expect(find.text('3층'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('hwp-info-진행자')), '홍길동');
    await tester.tap(find.text('내려받기'));
    await tester.pumpAndSettle();
    expect(result, {'장소': '3층', '진행자': '홍길동'});
  });
}
