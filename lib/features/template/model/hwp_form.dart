/// HWP 양식의 칸(표 왼쪽 이름 칸)마다 무엇을 채울지.
enum HwpFieldKind {
  none('비워 두기'),
  date('일시'),
  title('회의 제목'),
  participants('참석자'),
  agenda('안건 목록'),
  content('회의 내용'),
  summary('안건 1~3 요약'),
  decisions('결론 모음'),
  completed('한 일'),
  notice('기타 / 알림');

  const HwpFieldKind(this.label);

  /// 화면에 보일 이름.
  final String label;

  static HwpFieldKind fromName(String? name) =>
      values.asNameMap()[name] ?? HwpFieldKind.none;
}

/// 올린 HWP 양식은 이 크기까지(Firestore 문서 하나에 담는다).
const maxHwpFormBytes = 300 * 1024;

/// 양식 칸이 이만큼 넘으면 앞쪽만 쓴다.
const maxHwpFields = 60;

/// 칸 이름으로 채울 내용을 짐작한다. 사용자가 나중에 고칠 수 있다.
HwpFieldKind guessHwpFieldKind(String label) {
  final t = label.replaceAll(RegExp(r'\s+'), '');
  bool has(List<String> words) => words.any(t.contains);
  if (has(['일시', '날짜', '일자', '시간'])) return HwpFieldKind.date;
  if (has(['참석', '참여', '출석', '참가'])) return HwpFieldKind.participants;
  if (has(['회의명', '제목', '주제'])) return HwpFieldKind.title;
  if (has(['협의', '요약', '결과'])) return HwpFieldKind.summary;
  if (has(['결론', '결정'])) return HwpFieldKind.decisions;
  if (has(['한일', '완료', '진행사항', '추진'])) return HwpFieldKind.completed;
  if (has(['기타', '알림', '공지', '건의'])) return HwpFieldKind.notice;
  if (has(['안건'])) return HwpFieldKind.agenda;
  if (has(['내용'])) return HwpFieldKind.content;
  return HwpFieldKind.none;
}

/// 내장 버서커 양식의 칸 설정(장소·진행자·기록자는 비워 둔다).
const berserkerHwpFieldKinds = {
  '일시': HwpFieldKind.date,
  '참석자': HwpFieldKind.participants,
  '안건': HwpFieldKind.agenda,
  '회의내용': HwpFieldKind.content,
  '시설과의협의사항': HwpFieldKind.summary,
  '기타/알림': HwpFieldKind.notice,
};
