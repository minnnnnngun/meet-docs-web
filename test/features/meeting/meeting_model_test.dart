import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';

void main() {
  group('Meeting.fromJson', () {
    test('회의 목록 응답(안건 없음)을 읽는다', () {
      final m = Meeting.fromJson({
        'meeting_id': 3,
        'title': '기술 스택 결정',
        'status': 'recording',
        'status_label': 'failed',
        'created_at': '2026-08-20T01:02:03',
      });

      expect(m.meetingId, 3);
      expect(m.title, '기술 스택 결정');
      expect(m.statusLabel, 'failed');
      expect(m.agendaItems, isEmpty);
    });

    test('status_label이 없으면 pending으로 본다', () {
      final m = Meeting.fromJson({
        'meeting_id': 1,
        'title': 't',
        'status': 'recording',
        'created_at': '2026-08-20T00:00:00',
      });

      expect(m.statusLabel, 'pending');
    });

    test('안건 목록을 함께 읽는다', () {
      final m = Meeting.fromJson({
        'meeting_id': 1,
        'title': 't',
        'status': 'recording',
        'created_at': '2026-08-20T00:00:00',
        'agenda_items': [
          {'item_id': 10, 'agenda': '일정', 'order': 1, 'action_items': ['배포']},
        ],
      });

      expect(m.agendaItems.single.agenda, '일정');
      expect(m.agendaItems.single.actionItems, ['배포']);
    });
  });

  group('AgendaItem', () {
    test('빠진 필드는 빈 값으로 채운다', () {
      final a = AgendaItem.fromJson({});

      expect(a.agenda, '');
      expect(a.order, 0);
      expect(a.discussions, isEmpty);
      expect(a.actionChecked, isEmpty);
    });

    test('목록 필드가 배열이 아니면 빈 목록으로 본다', () {
      final a = AgendaItem.fromJson({'discussions': 'not a list', 'action_items': null});

      expect(a.discussions, isEmpty);
      expect(a.actionItems, isEmpty);
    });

    test('체크 배열이 할 일보다 짧으면 나머지는 체크 안 됨', () {
      final a = AgendaItem.fromJson({
        'action_items': ['a', 'b', 'c'],
        'action_checked': [true],
      });

      expect(a.isActionChecked(0), isTrue);
      expect(a.isActionChecked(1), isFalse);
      expect(a.isActionChecked(2), isFalse);
    });
  });

  group('AudioFile.displayName', () {
    test('이름을 붙였으면 그 이름을 쓴다', () {
      final f = AudioFile.fromJson({
        'transcript_id': 1,
        'meeting_id': 1,
        'audio_file_path': 'uploads/meeting_1.webm',
        'custom_name': '주간 회의',
      });

      expect(f.displayName, '주간 회의');
    });

    test('이름이 없거나 공백이면 파일명을 쓴다', () {
      final f = AudioFile.fromJson({
        'transcript_id': 1,
        'meeting_id': null,
        'audio_file_path': 'uploads/meeting_1.webm',
        'custom_name': '  ',
      });

      expect(f.displayName, 'meeting_1.webm');
      expect(f.meetingId, isNull);
    });
  });
}
