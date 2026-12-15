import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/firebase/combine_latest.dart';
import '../../../core/firebase/data_scope.dart';
import '../../meeting/model/meeting_model.dart';
import '../model/todo_entry.dart';

/// 모든 회의의 할 일을 한 목록으로 모은다(최근 회의 먼저).
/// 팀과 게스트 데이터가 섞이지 않도록 collectionGroup 대신
/// 자기 공간의 회의마다 안건을 구독한다.
class TodoRepository {
  TodoRepository(this._db, {this.scope = const DataScope.team()});

  final FirebaseFirestore _db;
  final DataScope scope;

  Stream<List<TodoEntry>> watchAll() {
    final meetings = scope.collection(_db, 'meetings');
    return switchMapStream(
      meetings.snapshots(),
      (QuerySnapshot<Map<String, dynamic>> snap) => combineLatestList([
        for (final doc in snap.docs)
          meetings
              .doc(doc.id)
              .collection('agendaItems')
              .snapshots()
              .map((items) => _entries(Meeting.fromFirestore(doc), items)),
      ]),
    ).map((perMeeting) {
      final entries = [for (final list in perMeeting) ...list];
      // 같은 회의 안에서는 안건 순서·할 일 순서를 유지한다(sort는 안정 정렬).
      entries.sort((a, b) => b.meetingCreatedAt.compareTo(a.meetingCreatedAt));
      return entries;
    });
  }

  static List<TodoEntry> _entries(
    Meeting meeting,
    QuerySnapshot<Map<String, dynamic>> items,
  ) => [
    for (final item
        in items.docs.map(AgendaItem.fromFirestore).toList()
          ..sort((a, b) => a.order.compareTo(b.order)))
      ...() {
        return [
          for (var i = 0; i < item.actionItems.length; i++)
            TodoEntry(
              meetingId: meeting.id,
              meetingTitle: meeting.title,
              meetingCreatedAt: meeting.createdAt,
              agendaItemId: item.id,
              agenda: agendaTitleOf(item),
              index: i,
              text: item.actionItems[i],
              checked: item.isActionChecked(i),
              checkedAt: item.actionCheckedTime(i),
            ),
        ];
      }(),
  ];
}
