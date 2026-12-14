import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/model/agenda_draft.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';

void main() {
  test('linesToList: 줄마다 한 항목, 빈 줄과 글머리 기호를 뗀다', () {
    expect(linesToList('• 첫째\n\n - 둘째 \n* 셋째\n   \n넷째'), [
      '첫째',
      '둘째',
      '셋째',
      '넷째',
    ]);
  });

  test('AgendaDraft.fromItem → toItem: 바꾸지 않으면 내용이 그대로다', () {
    final item = AgendaItem(
      id: 'i1',
      agenda: '예산',
      order: 0,
      content: '요약',
      discussions: ['a', 'b'],
      speakerPoints: ['화자1: x'],
      decision: '결론',
      completedItems: ['한 것'],
      actionItems: ['할 것'],
      actionChecked: [true],
    );
    final back = AgendaDraft.fromItem(item).toItem(0);
    expect(back.id, 'i1');
    expect(back.agenda, '예산');
    expect(back.content, '요약');
    expect(back.discussions, ['a', 'b']);
    expect(back.speakerPoints, ['화자1: x']);
    expect(back.decision, '결론');
    expect(back.completedItems, ['한 것']);
    expect(back.actionItems, ['할 것']);
    expect(back.actionChecked, [true]);
  });

  test('toItem: 할 일 글자가 같으면 체크 상태를 유지하고, 새 할 일은 체크 해제', () {
    final draft = AgendaDraft.fromItem(
      AgendaItem(
        id: 'i1',
        agenda: '배포',
        order: 0,
        actionItems: ['a', 'b'],
        actionChecked: [true, false],
      ),
    )..actions = '새 일\nb\na';
    final item = draft.toItem(3);
    expect(item.order, 3);
    expect(item.actionItems, ['새 일', 'b', 'a']);
    expect(item.actionChecked, [false, false, true]);
  });

  test('toItem: 빈 내용과 빈 결론은 null, 제목 앞뒤 공백을 뗀다', () {
    final item =
        (AgendaDraft.empty()
              ..agenda = '  새 안건  '
              ..content = '  '
              ..decision = '')
            .toItem(1);
    expect(item.id, '');
    expect(item.agenda, '새 안건');
    expect(item.content, isNull);
    expect(item.decision, isNull);
  });

  test('isBlank: 모든 칸이 비었을 때만 true', () {
    expect(AgendaDraft.empty().isBlank, isTrue);
    expect((AgendaDraft.empty()..decision = '결론').isBlank, isFalse);
  });
}
