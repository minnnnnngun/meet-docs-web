import 'package:cloud_firestore/cloud_firestore.dart';

/// 팀원이 아닌 사람(게스트)이 하루에 만들 수 있는 회의 수.
/// firestore.rules의 usage 규칙(<= 3)과 같아야 한다.
const guestDailyLimit = 3;

/// 한국 시간 기준 날짜 번호(1970-01-01부터 며칠째). firestore.rules todayKey()와 같다.
String usageDayKey(DateTime now) =>
    ((now.toUtc().millisecondsSinceEpoch + 32400000) ~/ 86400000).toString();

/// 데이터를 어디에 두는가. 팀원은 최상위 컬렉션을 함께 쓰고,
/// 게스트는 users/{uid} 아래에 자기 것만 둔다.
class DataScope {
  const DataScope.team() : uid = null;
  const DataScope.guest(String this.uid);

  final String? uid;

  bool get isGuest => uid != null;

  CollectionReference<Map<String, dynamic>> collection(
    FirebaseFirestore db,
    String name,
  ) => uid == null
      ? db.collection(name)
      : db.collection('users').doc(uid).collection(name);

  /// 게스트의 오늘 사용량 문서.
  DocumentReference<Map<String, dynamic>> usageDoc(
    FirebaseFirestore db,
    DateTime now,
  ) => db.doc('users/$uid/usage/${usageDayKey(now)}');
}
