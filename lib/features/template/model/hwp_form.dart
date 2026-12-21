// v13 (2026-12-21): '비워 두기'를 '직접 적기'로, 사람이 적는 칸(userHwpFieldKinds)과 값으로 보이는 칸 이름 거르기.
// v11 (2026-12-21): HwpFieldKind.ai — 규칙으로 모르는 칸은 AI가 칸 이름에 맞게 쓴다.
/// HWP 양식의 칸(표 왼쪽 이름 칸)마다 무엇을 채울지.
enum HwpFieldKind {
  /// 사람이 적는 칸(템플릿에 적어 두거나 HWP를 받을 때 적는다).
  none('직접 적기'),
  date('일시'),
  title('회의 제목'),
  participants('참석자'),
  place('장소'),
  host('진행자'),
  recorder('기록자'),
  agenda('안건 목록'),
  content('회의 내용'),
  summary('안건 1~3 요약'),
  decisions('결론 모음'),
  notice('기타 / 알림'),

  /// 칸 이름을 보고 AI가 회의록에서 맞는 내용을 골라 쓴다(받을 때 확인·수정).
  ai('AI가 칸 이름에 맞게 작성');

  const HwpFieldKind(this.label);

  /// 화면에 보일 이름.
  final String label;

  static HwpFieldKind fromName(String? name) =>
      values.asNameMap()[name] ?? HwpFieldKind.none;
}

/// 사람이 적는 칸 종류(나머지는 앱·AI가 회의록으로 채운다).
const userHwpFieldKinds = {
  HwpFieldKind.none,
  HwpFieldKind.participants,
  HwpFieldKind.place,
  HwpFieldKind.host,
  HwpFieldKind.recorder,
};

/// 칸 이름이 아니라 이미 적힌 값으로 보이는 글(날짜·시간·숫자). 양식을 읽을 때 뺀다.
bool looksLikeFilledValue(String label) {
  final t = label.trim();
  return RegExp(r'\d{4}\s*[년.\-/]').hasMatch(t) ||
      RegExp(r'\d{1,2}\s*:\s*\d{2}').hasMatch(t) ||
      RegExp(r'^[\d\s.,:/\-()]+$').hasMatch(t);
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
  if (has(['장소', '위치'])) return HwpFieldKind.place;
  if (has(['진행자', '사회', '주관'])) return HwpFieldKind.host;
  if (has(['기록', '서기', '작성자'])) return HwpFieldKind.recorder;
  if (has(['회의명', '제목', '주제'])) return HwpFieldKind.title;
  if (has(['협의', '요약', '결과'])) return HwpFieldKind.summary;
  if (has(['결론', '결정'])) return HwpFieldKind.decisions;
  if (has(['기타', '알림', '공지', '건의'])) return HwpFieldKind.notice;
  if (has(['안건'])) return HwpFieldKind.agenda;
  if (has(['내용'])) return HwpFieldKind.content;
  // 규칙으로 모르는 칸(향후 계획, 건의 사항 등)은 AI가 칸 이름에 맞게 쓴다.
  return HwpFieldKind.ai;
}

/// 내장 버서커 양식의 칸 설정(칸 이름의 띄어쓰기는 맞출 때 무시한다).
const berserkerHwpFieldKinds = {
  '일시': HwpFieldKind.date,
  '장소': HwpFieldKind.place,
  '진행자': HwpFieldKind.host,
  '기록자': HwpFieldKind.recorder,
  '참석자': HwpFieldKind.participants,
  '안건': HwpFieldKind.agenda,
  '회의 내용': HwpFieldKind.content,
  '시설과의 협의사항': HwpFieldKind.summary,
  '기타 / 알림': HwpFieldKind.notice,
};

/// 녹음으로는 알 수 없어 HWP로 받을 때 늘 묻는 칸.
const askedHwpFieldKinds = {
  HwpFieldKind.place,
  HwpFieldKind.host,
  HwpFieldKind.recorder,
  HwpFieldKind.participants,
};
