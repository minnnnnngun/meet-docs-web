// v7 (2026-12-16): applyTemplate — 정리한 뒤 양식을 바꾼다.
// v5 (2026-12-16): 정리 중 미리보기(previewItems·previewDrafting)를 저장하고, 정리가 끝나거나
//   실패하면 지운다(savePreview).
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/firebase/combine_latest.dart';
import '../../../core/firebase/data_scope.dart';
import '../../processing/ai/errors.dart';
import '../model/meeting_model.dart';

/// 회의록(meetings)과 안건(meetings/{id}/agendaItems) 읽기·쓰기.
/// 모든 쓰기는 updatedAt을 갱신한다 — 처리 중단 감지(Meeting.isStalled)에 쓰인다.
class MeetingRepository {
  MeetingRepository(
    this._db,
    this._currentEmail, {
    this.scope = const DataScope.team(),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final FirebaseFirestore _db;
  final String? Function() _currentEmail;
  final DataScope scope;
  final DateTime Function() _now;

  CollectionReference<Map<String, dynamic>> get _meetings =>
      scope.collection(_db, 'meetings');
  CollectionReference<Map<String, dynamic>> _items(String id) =>
      _meetings.doc(id).collection('agendaItems');

  static Map<String, dynamic> get _touch => {
    'updatedAt': FieldValue.serverTimestamp(),
  };

  Stream<List<Meeting>> watchAll() => _meetings
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(Meeting.fromFirestore).toList());

  /// 목록 화면용: 회의마다 안건까지 붙인다(제목 아래 안건 요약에 쓴다).
  Stream<List<Meeting>> watchAllWithAgenda() => switchMapStream(
    _meetings.orderBy('createdAt', descending: true).snapshots(),
    (QuerySnapshot<Map<String, dynamic>> snap) => combineLatestList([
      for (final doc in snap.docs)
        _items(doc.id)
            .orderBy('order')
            .snapshots()
            .map(
              (items) => Meeting.fromFirestore(
                doc,
                agendaItems: items.docs.map(AgendaItem.fromFirestore).toList(),
              ),
            ),
    ]),
  );

  Stream<Meeting> watch(String id) => combineLatest2(
    _meetings.doc(id).snapshots(),
    _items(id).orderBy('order').snapshots(),
    (doc, items) {
      // 다른 팀원이 지웠거나 잘못된 주소.
      if (!doc.exists) {
        throw const UserFacingException('삭제되었거나 찾을 수 없는 회의록입니다.');
      }
      return Meeting.fromFirestore(
        doc,
        agendaItems: items.docs.map(AgendaItem.fromFirestore).toList(),
      );
    },
  );

  Future<String> create({
    required String title,
    required String audioFileName,
    String? templateId,
    required List<String> sectionTitles,
    List<String> participants = const [],
    String? place,
    String? host,
    String? recorder,
  }) async {
    final names = participants.map((p) => p.trim()).where((p) => p.isNotEmpty);
    String? orNull(String? v) =>
        v == null || v.trim().isEmpty ? null : v.trim();
    final ref = _meetings.doc();
    final data = {
      'title': title,
      if (names.isNotEmpty) 'participants': names.join(', '),
      'place': ?orNull(place),
      'host': ?orNull(host),
      'recorder': ?orNull(recorder),
      'audioFileName': audioFileName,
      'templateId': templateId,
      'sectionTitles': sectionTitles,
      'status': MeetingStatus.transcribing.name,
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': _currentEmail(),
      ..._touch,
    };
    if (!scope.isGuest) {
      await ref.set(data);
      return ref.id;
    }
    // 게스트: 오늘 사용량 +1과 회의 생성을 한 번에(보안 규칙이 둘을 함께 검사한다).
    final usage = scope.usageDoc(_db, _now());
    var id = '';
    await _db.runTransaction((tx) async {
      final snap = await tx.get(usage);
      final used = (snap.data()?['count'] as num?)?.toInt() ?? 0;
      if (used >= guestDailyLimit) {
        throw const UserFacingException(
          '체험 계정은 하루 $guestDailyLimit건까지 만들 수 있습니다. 내일 다시 이용해 주세요.',
        );
      }
      tx.set(usage, {'count': used + 1});
      // 보안 규칙이 "날짜번호-몇번째" ID를 요구한다(사용량 1로 여러 개 못 만들게).
      id = '${usageDayKey(_now())}-${used + 1}';
      tx.set(_meetings.doc(id), data);
    });
    return id;
  }

  /// 게스트의 오늘 사용 건수(팀원은 항상 0).
  Stream<int> watchTodayUsage() => scope.isGuest
      ? scope
            .usageDoc(_db, _now())
            .snapshots()
            .map((s) => (s.data()?['count'] as num?)?.toInt() ?? 0)
      : Stream.value(0);

  Future<void> updateProgress(
    String id, {
    required int done,
    required int total,
  }) => _meetings.doc(id).update({
    'status': MeetingStatus.transcribing.name,
    'progress': {'done': done, 'total': total},
    'error': FieldValue.delete(),
    ..._touch,
  });

  Future<void> saveTranscript(
    String id,
    String rawText, {
    int? durationSec,
    int? transcribeSec,
    int? chunks,
    String? audioFormat,
  }) => _meetings.doc(id).update({
    'rawText': rawText,
    'durationSec': ?durationSec,
    'timings.transcribeSec': ?transcribeSec,
    'timings.chunks': ?chunks,
    'processing.audio': ?audioFormat,
    'status': MeetingStatus.analyzing.name,
    ..._touch,
  });

  /// 정리한 뒤 양식을 바꾼다. 장소·진행자·기록자·참석자는 비어 있을 때만 양식 값으로 채운다.
  Future<void> applyTemplate(
    Meeting meeting, {
    required String? templateId,
    required List<String> sectionTitles,
    List<String> participants = const [],
    String? place,
    String? host,
    String? recorder,
  }) {
    String? fill(String? now, String? value) =>
        (now ?? '').trim().isEmpty && (value ?? '').trim().isNotEmpty
        ? value!.trim()
        : null;
    final names = participants
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .join(', ');
    return _meetings.doc(meeting.id).update({
      'templateId': templateId,
      'sectionTitles': sectionTitles,
      'participants': ?fill(meeting.participants, names),
      'place': ?fill(meeting.place, place),
      'host': ?fill(meeting.host, host),
      'recorder': ?fill(meeting.recorder, recorder),
      ..._touch,
    });
  }

  Future<void> setAnalyzing(String id) => _meetings.doc(id).update({
    'status': MeetingStatus.analyzing.name,
    'error': FieldValue.delete(),
    ..._noPreview,
    ..._touch,
  });

  /// 기존 안건을 모두 지우고 새 안건으로 바꾼 뒤 완료 처리(한 번의 batch).
  Future<void> saveAgenda(
    String id,
    List<AgendaItem> items, {
    int? analyzeSec,
    String? analyzer,
  }) async {
    final old = await _items(id).get();
    final batch = _db.batch();
    for (final d in old.docs) {
      batch.delete(d.reference);
    }
    for (final item in items) {
      batch.set(_items(id).doc(), item.toFirestore());
    }
    batch.update(_meetings.doc(id), {
      'status': MeetingStatus.completed.name,
      'error': FieldValue.delete(),
      ..._noPreview,
      'timings.analyzeSec': ?analyzeSec,
      'processing.analyzer': ?analyzer,
      ..._touch,
    });
    await batch.commit();
  }

  /// 사람이 고친 회의록 저장. 있던 안건은 같은 id로 덮어써서 할 일 연결을
  /// 유지하고, id가 없는 안건은 새로 만들고, 목록에서 빠진 안건은 지운다.
  Future<void> updateAgenda(String id, List<AgendaItem> items) async {
    final old = await _items(id).get();
    final keep = {
      for (final i in items)
        if (i.id.isNotEmpty) i.id,
    };
    final batch = _db.batch();
    for (final d in old.docs) {
      if (!keep.contains(d.id)) batch.delete(d.reference);
    }
    for (final item in items) {
      final ref = item.id.isEmpty ? _items(id).doc() : _items(id).doc(item.id);
      batch.set(ref, item.toFirestore());
    }
    batch.update(_meetings.doc(id), {
      'editedAt': FieldValue.serverTimestamp(),
      ..._touch,
    });
    await batch.commit();
  }

  /// 정리 중 미리보기를 지우는 값.
  static final _noPreview = {
    'previewItems': FieldValue.delete(),
    'previewDrafting': FieldValue.delete(),
  };

  /// 정리 중에 지금까지 정리된 안건(제목·요약·결론)을 남긴다 — 다른 탭·기기에서도 보이게.
  Future<void> savePreview(
    String id,
    List<AgendaItem> items,
    String? drafting,
  ) => _meetings.doc(id).update({
    'previewItems': [
      for (final i in items.take(20))
        {'agenda': i.agenda, 'content': ?i.content, 'decision': ?i.decision},
    ],
    'previewDrafting': drafting ?? FieldValue.delete(),
    ..._touch,
  });

  Future<void> markFailed(String id, String message) =>
      _meetings.doc(id).update({
        'status': MeetingStatus.failed.name,
        'error': message,
        ..._noPreview,
        ..._touch,
      });

  Future<void> updateRawText(String id, String rawText) =>
      _meetings.doc(id).update({'rawText': rawText, ..._touch});

  /// HWP 양식에 쓸 장소·진행자·기록자·참석자를 저장한다(빈 값은 지운다).
  Future<void> updateHwpInfo(
    String id, {
    required String place,
    required String host,
    required String recorder,
    required String participants,
    Map<String, String> extra = const {},
  }) {
    Object value(String v) => v.trim().isEmpty ? FieldValue.delete() : v.trim();
    final kept = {
      for (final e in extra.entries)
        if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
    };
    return _meetings.doc(id).update({
      'place': value(place),
      'host': value(host),
      'recorder': value(recorder),
      'participants': value(participants),
      'hwpExtra': kept.isEmpty ? FieldValue.delete() : kept,
      ..._touch,
    });
  }

  Future<void> rename(String id, String title) =>
      _meetings.doc(id).update({'title': title, ..._touch});

  /// Firestore는 하위 컬렉션을 같이 지우지 않으므로 안건까지 직접 지운다
  /// (남으면 할 일 모아보기에 삭제한 회의의 할 일이 보인다).
  Future<void> delete(String id) async {
    final items = await _items(id).get();
    final batch = _db.batch();
    for (final d in items.docs) {
      batch.delete(d.reference);
    }
    batch.delete(_meetings.doc(id));
    await batch.commit();
  }

  /// [index]는 화면이 본 위치, [text]는 그 할 일의 글자. 그사이 다른 삭제로
  /// 위치가 밀렸으면 글자로 다시 찾고, 없으면 아무것도 바꾸지 않는다.
  Future<void> setActionChecked(
    String meetingId,
    String itemId,
    int index,
    bool checked,
    String text,
  ) => _updateActions(meetingId, itemId, index, text, (items, checks, at, i) {
    checks[i] = checked;
    at[i] = checked ? _now().millisecondsSinceEpoch : 0;
  });

  Future<void> deleteActionItem(
    String meetingId,
    String itemId,
    int index,
    String text,
  ) => _updateActions(meetingId, itemId, index, text, (items, checks, at, i) {
    items.removeAt(i);
    checks.removeAt(i);
    at.removeAt(i);
  });

  /// actionChecked는 actionItems보다 짧을 수 있어 먼저 길이를 맞춘 뒤 고친다.
  Future<void> _updateActions(
    String meetingId,
    String itemId,
    int index,
    String text,
    void Function(
      List<String> items,
      List<bool> checks,
      List<int> checkedAt,
      int index,
    )
    change,
  ) => _db.runTransaction((tx) async {
    final ref = _items(meetingId).doc(itemId);
    final item = AgendaItem.fromFirestore(await tx.get(ref));
    final items = [...item.actionItems];
    final checks = [
      for (var i = 0; i < items.length; i++) item.isActionChecked(i),
    ];
    final checkedAt = [
      for (var i = 0; i < items.length; i++)
        item.actionCheckedTime(i)?.millisecondsSinceEpoch ?? 0,
    ];
    final i = index < items.length && items[index] == text
        ? index
        : items.indexOf(text);
    if (i < 0) return;
    change(items, checks, checkedAt, i);
    tx.update(ref, {
      'actionItems': items,
      'actionChecked': checks,
      'actionCheckedAt': checkedAt,
    });
    tx.update(_meetings.doc(meetingId), _touch);
  });
}
