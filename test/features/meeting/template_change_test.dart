// v9 (2026-12-17): 기본·버서커끼리는 원문이 있어도 바로 바꾸는지 본다.
// v7 (2026-12-16): 새 파일. 정리가 끝난 회의록에서 양식을 바꾸는 테스트.
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/theme/workspace_theme.dart';
import 'package:meet_docs_web/features/meeting/data/meeting_repository.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/meeting/provider/meeting_provider.dart';
import 'package:meet_docs_web/features/meeting/view/template_change_button.dart';
import 'package:meet_docs_web/features/template/model/template_model.dart';
import 'package:meet_docs_web/features/template/provider/template_provider.dart';

void main() {
  testWidgets('기본 → 버서커는 원문이 있어도 다시 정리하지 않고 바로 바꾼다', (tester) async {
    final db = FakeFirebaseFirestore();
    final repo = MeetingRepository(db, () => 'member@example.com');
    final id = await repo.create(
      title: '주간 회의',
      audioFileName: 'a.mp3',
      sectionTitles: const [],
    );
    await repo.updateRawText(id, '받아 둔 원문');
    final meeting = Meeting.fromFirestore(await db.doc('meetings/$id').get());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          meetingRepositoryProvider.overrideWithValue(repo),
          templatesProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        child: MaterialApp(
          theme: workspaceTheme(),
          home: Scaffold(body: TemplateChangeButton(meeting: meeting)),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('양식: $defaultMeetingTemplateName'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('template-change')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('template-pick-$berserkerTemplateId')),
    );
    await tester.pumpAndSettle();

    final d = (await db.doc('meetings/$id').get()).data()!;
    expect(d['templateId'], berserkerTemplateId);
    expect(d['sectionTitles'], [berserkerFormMarker]);
    expect(find.textContaining('바꿨어요'), findsOneWidget);
  });

  test('버서커 표시만 있는 예전 회의도 버서커 양식으로 본다', () {
    final m = Meeting(
      id: 'm',
      title: 't',
      status: MeetingStatus.completed,
      createdAt: DateTime(2026, 12, 16),
      sectionTitles: const [berserkerFormMarker],
    );
    expect(currentTemplateId(m), berserkerTemplateId);
  });
}
