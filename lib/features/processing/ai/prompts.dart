// v8 (2026-12-17): regroupSource — 양식을 바꿀 때 정리된 안건을 원문 대신 읽힌다.
// v3 (2026-12-16): Claude가 쓰는 양을 줄여 정리를 빠르게 한다. 다섯 필드(content·discussions·
//   speakerPoints·decision·actionItems)는 모두 화면·내보내기·할 일에 쓰여 그대로 두고,
//   길이와 개수 상한(agendaLimits)을 지시에 넣었다.
// v4 (2026-12-16): 발언자별 정리(speakerPoints)를 만들지 않게 했다. 지시에서 필드를 빼고,
//   "이름: 발언" 형식 목록도 쓰지 말라고 한다(결과 읽기에서도 버린다).
// v5 (2026-12-16): 긴 회의는 앞부분을 받아쓰는 대로 먼저 정리하고 뒷부분만 이어서 정리한다.
//   앞부분([firstPart])·뒷부분([earlier]) 지시를 더했다. 제목 고르는 규칙은 analysisTitles로 뺐다.
import '../../meeting/model/meeting_model.dart';
import '../../template/model/template_model.dart';

/// 안건 하나에 쓰는 목록 개수 상한(정리 지시와 결과 읽기에 함께 쓴다).
const maxDiscussions = 5;
const maxSpeakerPoints = 8;
const maxActionItems = 5;

/// 받아쓰기 지시. 조각으로 나눈 음성이면 앞 조각의 끝부분을 넘겨
/// 화자 표기와 문맥이 이어지게 한다.
/// 자주 쓰는 용어 안내 문단(없으면 빈 문자열).
String _termsBlock(List<String> terms) {
  final list = terms.map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
  if (list.isEmpty) return '';
  return '\n자주 쓰는 용어(사람·프로젝트 이름 등). 발음이 비슷하면 이 표기를 쓰세요: '
      '${list.join(', ')}\n';
}

String transcribePrompt({String? previousTail, List<String> terms = const []}) {
  final buf = StringBuffer()
    ..writeln('다음 회의 음성을 한국어로 빠짐없이 받아써 주세요.')
    ..writeln('- 화자가 바뀌면 줄을 바꾸고 "화자1:", "화자2:"처럼 표기하세요.')
    ..writeln('- 요약하거나 설명을 덧붙이지 말고 받아쓴 내용만 출력하세요.')
    ..writeln('- 말이 없는 구간은 건너뛰세요.')
    ..write(_termsBlock(terms));
  if (previousTail != null && previousTail.trim().isNotEmpty) {
    buf
      ..writeln()
      ..writeln('이 음성은 앞 부분에 이어집니다. 이전 부분의 마지막 내용은 다음과 같습니다.')
      ..writeln('같은 사람에게는 같은 화자 번호를 쓰세요:')
      ..writeln('"""')
      ..writeln(previousTail.trim())
      ..writeln('"""');
  }
  return buf.toString();
}

/// 템플릿이 정한 안건 제목(비면 기본 양식).
List<String> analysisTitles(List<String> sectionTitles) => sectionTitles
    .map((t) => t.trim())
    .where(
      (t) =>
          t.isNotEmpty && t != '기타' && t != '회의 안건' && t != berserkerFormMarker,
    )
    .toList();

/// 안건 정리 지시. [sectionTitles]가 비면 기본 양식을 쓴다.
/// [participants]가 있으면 화자 번호 대신 실제 이름으로 정리하게 한다.
/// 긴 회의를 둘로 나눠 정리할 때: 앞부분은 [firstPart], 뒷부분은 앞부분 결과를 [earlier]로 준다.
String analyzePrompt(
  String rawText,
  List<String> sectionTitles, {
  List<String> participants = const [],
  List<String> terms = const [],
  bool firstPart = false,
  List<AgendaItem> earlier = const [],
}) {
  final berserker = sectionTitles.contains(berserkerFormMarker);
  final titles = analysisTitles(sectionTitles);
  final buf = StringBuffer()
    ..writeln('아래 회의 원문을 회의록 안건으로 정리해 JSON 배열로만 답하세요.')
    ..writeln();
  if (titles.isEmpty) {
    buf
      ..writeln('양식: 기본 회의록 양식(회의 안건 → 안건 1, 안건 2, 안건 3 → 기타).')
      ..writeln('- 논의된 주요 주제를 중요한 순서로 최대 3개 골라 안건 1~3으로 만드세요.')
      ..writeln(
        '- agenda에는 무엇을 논의했는지 알 수 있는 구체적인 주제 이름(예: "서버 컴퓨터 도입")을 쓰고, "안건 2"처럼 번호만 쓰지 마세요.',
      )
      ..writeln('- 나머지 주제는 뒤에 이어 붙이면 화면에서 "기타"로 묶입니다.');
    if (berserker) {
      buf
        ..writeln(
          '- 공지·알림·다음 일정 안내는 agenda를 "$berserkerNoticeTitle"로 하는 항목 하나에 모아 맨 뒤에 두세요.',
        )
        ..writeln('- 해당 내용이 없으면 이 항목은 만들지 마세요.');
    }
  } else {
    buf
      ..writeln('양식: 다음 안건 제목을 이 순서대로 사용하세요.')
      ..writeln('- agenda 값은 아래 제목과 정확히 같게 쓰세요.');
    for (final (i, t) in titles.indexed) {
      buf.writeln('  ${i + 1}. $t');
    }
    buf.writeln('- 어느 제목에도 맞지 않는 주제는 뒤에 이어 붙이면 화면에서 "기타"로 묶입니다.');
  }
  final names = participants.map((p) => p.trim()).where((p) => p.isNotEmpty);
  if (names.isNotEmpty) {
    buf
      ..writeln()
      ..writeln('참석자: ${names.join(', ')}')
      ..writeln('- 원문의 화자 번호(화자1 등)가 누구인지 대화에서 알 수 있으면 참석자 이름으로 쓰세요.')
      ..writeln('- 알 수 없으면 화자 번호를 그대로 두세요. 이름을 추측해 붙이지 마세요.');
  }
  buf.write(_termsBlock(terms));
  buf
    ..writeln()
    ..writeln('각 항목 필드: agenda(안건 제목), content(요약), discussions(논의 내용 목록),')
    ..writeln('decision(결론, 없으면 null), actionItems(앞으로 할 일 목록).')
    ..writeln(
      '발언자별 정리는 하지 마세요. speakerPoints 필드를 만들지 말고, discussions도 "이름: 발언"처럼 사람별로 나누지 말고 논의된 내용 중심으로 쓰세요.',
    )
    ..writeln()
    ..writeln('분량 (짧고 핵심만):')
    ..writeln('- content: 1~2문장.')
    ..writeln('- discussions: 최대 $maxDiscussions개, 항목마다 한 문장.')
    ..writeln('- decision: 한 문장(없으면 null).')
    ..writeln('- actionItems: 최대 $maxActionItems개, 짧은 명사형 문장.')
    ..writeln('- 같은 내용을 여러 필드에 되풀이하지 마세요.')
    ..writeln('agenda에는 주제 이름만 쓰고 "안건 1:", "1." 같은 번호 머리말은 붙이지 마세요.')
    ..writeln()
    ..writeln('할 일·한 일 규칙 (반드시 지키세요):')
    ..writeln('- 앞으로 할 일은 actionItems에만 넣으세요.')
    ..writeln(
      '- content, discussions, decision에는 "할 일:", "한 일:", "해야 할 일", "완료한 일" 같은 목록이나 문장을 쓰지 마세요.',
    )
    ..writeln(
      '- 이미 끝낸 일(한 일)은 따로 정리하지 마세요. 논의에 꼭 필요하면 논의 내용 안에서 한 문장으로만 언급하세요.',
    )
    ..writeln('원문에 없는 내용은 지어내지 마세요.');
  if (firstPart) {
    buf
      ..writeln()
      ..writeln('이 원문은 회의의 앞부분입니다. 뒷부분은 따로 정리해 합칩니다.')
      ..writeln('- 앞부분에 나온 내용만 정리하세요. 뒷부분을 짐작해 쓰지 마세요.');
  } else if (earlier.isNotEmpty) {
    buf
      ..writeln()
      ..writeln('이 원문은 회의의 뒷부분입니다. 앞부분은 이미 아래처럼 정리했습니다(참고용):')
      ..writeln('"""');
    for (final e in earlier) {
      final summary = e.content?.trim() ?? '';
      buf.writeln('- ${e.agenda}${summary.isEmpty ? '' : ': $summary'}');
    }
    buf
      ..writeln('"""')
      ..writeln('- 뒷부분에 나온 내용만 정리하세요. 앞부분 정리를 다시 쓰지 마세요.')
      ..writeln(
        '- 앞부분과 같은 주제가 이어지면 agenda를 앞부분 제목과 글자 그대로 똑같이 쓰고, 뒷부분에서 새로 나온 내용만 쓰세요.',
      )
      ..writeln('- 뒷부분에 다시 나오지 않은 앞부분 주제는 쓰지 마세요.');
  }
  buf
    ..writeln()
    ..writeln('원문:')
    ..writeln('"""')
    ..writeln(rawText)
    ..writeln('"""');
  return buf.toString();
}

/// 양식을 바꿀 때 원문 대신 읽힐 글: 이미 정리된 안건 전체.
String regroupSource(List<AgendaItem> items) {
  final buf = StringBuffer()
    ..writeln('(이 글은 회의 원문이 아니라 이미 정리된 회의록입니다.')
    ..writeln(' 내용을 빠뜨리거나 새로 지어내지 말고, 아래 양식의 안건에 맞춰 옮겨 담으세요.)');
  for (final it in items) {
    buf
      ..writeln()
      ..writeln('## ${it.agenda}');
    final content = it.content?.trim() ?? '';
    if (content.isNotEmpty) buf.writeln(content);
    for (final d in it.discussions) {
      if (d.trim().isNotEmpty) buf.writeln('- ${d.trim()}');
    }
    final decision = it.decision?.trim() ?? '';
    if (decision.isNotEmpty) buf.writeln('결론 — $decision');
    final todos = it.actionItems.where((a) => a.trim().isNotEmpty).toList();
    if (todos.isNotEmpty) {
      buf.writeln('해야 할 일(actionItems로 옮기세요):');
      for (final a in todos) {
        buf.writeln('- ${a.trim()}');
      }
    }
  }
  return buf.toString().trim();
}
