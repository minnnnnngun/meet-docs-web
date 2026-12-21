// v13 (2026-12-21): none은 '사람이 직접 적는 칸'으로 알린다.
// v12 (2026-12-21): 새 파일. HWP 양식을 올리면 AI가 칸 이름을 읽고 칸마다 채울 내용을 고른다.
//   AI가 못 하면(실패·모르는 답) 단어 규칙(guessHwpFieldKind)으로 고른 값을 쓴다.
import '../../meeting/export/hwp_ai_fields.dart';
import '../../processing/ai/json_writer.dart';
import 'hwp_form.dart';

/// 칸 종류마다 AI에게 알려 줄 뜻.
const _meanings = {
  HwpFieldKind.date: '회의 날짜(일시, 일자, 날짜, 회의 일자)',
  HwpFieldKind.title: '회의 제목(회의명, 주제)',
  HwpFieldKind.participants: '참석자 이름(참석자, 참여 인원, 출석)',
  HwpFieldKind.place: '회의 장소',
  HwpFieldKind.host: '회의 진행자(사회자, 주관)',
  HwpFieldKind.recorder: '회의록 작성자(기록자, 서기)',
  HwpFieldKind.agenda: '안건 제목 목록',
  HwpFieldKind.content: '회의에서 논의한 내용 전체(회의 내용, 논의 내용)',
  HwpFieldKind.summary: '안건 1~3을 한 문장씩 요약(협의 사항, 결과 요약)',
  HwpFieldKind.decisions: '결정·결론 모음(결정 사항, 의결 사항)',
  HwpFieldKind.notice: '공지·알림·기타 안내',
  HwpFieldKind.ai: '위에 없는 내용(향후 계획, 건의 사항, 예산 등). AI가 칸 이름에 맞게 회의록에서 골라 씀',
  HwpFieldKind.none: '회의록으로 알 수 없어 사람이 직접 적는 칸(서명, 결재, 비고, 소속, 확인란 등)',
};

String hwpKindPrompt(List<String> labels) {
  final buf = StringBuffer()
    ..writeln('한글 회의록 양식의 칸 이름을 보고, 칸마다 회의록의 어떤 내용을 채울지 골라 JSON 배열로만 답하세요.')
    ..writeln('형식: [{"label": "칸 이름", "text": "종류 코드"}]')
    ..writeln('- label은 아래 칸 이름을 그대로 쓰고, 칸마다 하나씩 답하세요.')
    ..writeln('- text에는 아래 종류 코드 중 하나만 쓰세요.')
    ..writeln()
    ..writeln('종류 코드:');
  for (final e in _meanings.entries) {
    buf.writeln('- ${e.key.name}: ${e.value}');
  }
  buf
    ..writeln()
    ..writeln('칸 이름:');
  for (final (i, l) in labels.indexed) {
    buf.writeln('${i + 1}. $l');
  }
  return buf.toString().trim();
}

/// AI가 고른 칸 종류. AI가 답하지 않거나 모르는 코드를 쓴 칸은 [fallback] 값을 쓴다.
Future<Map<String, HwpFieldKind>> classifyHwpFields(
  Map<String, HwpFieldKind> fallback,
  JsonWriter writer,
) async {
  final labels = fallback.keys.toList();
  if (labels.isEmpty) return fallback;
  final codes = parseHwpFieldTexts(
    await writer.writeJson(hwpKindPrompt(labels)),
    labels,
  );
  final byName = HwpFieldKind.values.asNameMap();
  return {
    for (final e in fallback.entries)
      e.key: byName[codes[e.key]?.trim()] ?? e.value,
  };
}
