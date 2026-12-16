// v5 (2026-12-16): 정리 중 미리보기(previewItems·previewDrafting)를 읽는다 — 처리하는 탭이
//   아니어도(다른 탭·기기) 정리된 안건이 먼저 보이게.
import 'package:cloud_firestore/cloud_firestore.dart';

import 'task_lines.dart';

/// 회의록 처리 상태. Firestore `meetings.status`에 이름 그대로 저장한다.
enum MeetingStatus { transcribing, analyzing, completed, failed }

/// 처리 중인데 이 시간 넘게 갱신이 없으면 중단된 것으로 본다
/// (브라우저 처리 방식이라 탭을 닫으면 처리가 멈춘다).
const stalledAfter = Duration(minutes: 10);

typedef Progress = ({int done, int total});

class Meeting {
  final String id;
  final String title;
  final MeetingStatus status;
  final Progress? progress;
  final String? error;
  final String? templateId;
  final List<String> sectionTitles;
  final String audioFileName;
  final int? durationSec;
  final String? rawText;
  final String? participants;

  /// HWP 양식의 장소·진행자·기록자 칸(녹음으로는 알 수 없어 내려받을 때 묻는다).
  final String? place;
  final String? host;
  final String? recorder;

  /// 앱이 채울 내용이 없는 HWP 칸에 사용자가 적은 글(칸 이름 → 글).
  final Map<String, String> hwpExtra;

  /// 처리에 걸린 시간(초): transcribeSec(음성 준비+받아쓰기), analyzeSec(정리),
  /// chunks(받아쓴 조각 수). 속도 개선 근거로 쓴다.
  final Map<String, int> timings;

  /// 처리 방식: audio(opus | wav | original, 여럿이면 +로 이음), analyzer(claude-fast | claude | gemini).
  final Map<String, String> processing;

  /// 정리 중에 지금까지 정리된 안건(제목·요약·결론만). 정리가 끝나면 지운다.
  final List<AgendaItem> previewItems;

  /// 정리 중에 지금 쓰고 있는 안건 제목.
  final String? previewDrafting;

  /// 참석자 이름 목록(쉼표로 저장된 [participants]를 나눈 것).
  List<String> get participantList => (participants ?? '')
      .split(',')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  final DateTime createdAt;
  final DateTime? updatedAt;
  final List<AgendaItem> agendaItems;

  Meeting({
    required this.id,
    required this.title,
    required this.status,
    required this.createdAt,
    this.progress,
    this.error,
    this.templateId,
    this.sectionTitles = const [],
    this.audioFileName = '',
    this.durationSec,
    this.rawText,
    this.participants,
    this.place,
    this.host,
    this.recorder,
    this.hwpExtra = const {},
    this.timings = const {},
    this.processing = const {},
    this.previewItems = const [],
    this.previewDrafting,
    this.updatedAt,
    this.agendaItems = const [],
  });

  factory Meeting.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    List<AgendaItem> agendaItems = const [],
  }) {
    final d = doc.data() ?? const <String, dynamic>{};
    final p = d['progress'];
    return Meeting(
      id: doc.id,
      title: d['title'] as String? ?? '',
      status:
          MeetingStatus.values.asNameMap()[d['status']] ?? MeetingStatus.failed,
      progress: p is Map && p['done'] is int && p['total'] is int
          ? (done: p['done'] as int, total: p['total'] as int)
          : null,
      error: d['error'] as String?,
      templateId: d['templateId'] as String?,
      sectionTitles: strList(d['sectionTitles']),
      audioFileName: d['audioFileName'] as String? ?? '',
      durationSec: d['durationSec'] as int?,
      rawText: d['rawText'] as String?,
      participants: d['participants'] as String?,
      place: d['place'] as String?,
      host: d['host'] as String?,
      recorder: d['recorder'] as String?,
      hwpExtra: {
        if (d['hwpExtra'] case final Map<String, dynamic> m)
          for (final e in m.entries)
            if (e.value is String) e.key: e.value as String,
      },
      timings: {
        if (d['timings'] case final Map<String, dynamic> m)
          for (final e in m.entries)
            if (e.value is num) e.key: (e.value as num).toInt(),
      },
      processing: {
        if (d['processing'] case final Map<String, dynamic> m)
          for (final e in m.entries)
            if (e.value is String) e.key: e.value as String,
      },
      previewItems: [
        if (d['previewItems'] case final List<dynamic> list)
          for (final (i, m) in list.indexed)
            if (m is Map)
              AgendaItem(
                agenda: m['agenda']?.toString() ?? '',
                order: i,
                content: m['content'] as String?,
                decision: m['decision'] as String?,
              ),
      ],
      previewDrafting: d['previewDrafting'] as String?,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      // 필드는 있는데 비어 있으면 서버 시각을 기다리는 중(방금 쓴 것) — 지금으로 본다.
      updatedAt:
          (d['updatedAt'] as Timestamp?)?.toDate() ??
          (d.containsKey('updatedAt') ? DateTime.now() : null),
      agendaItems: agendaItems,
    );
  }

  bool get isProcessing =>
      status == MeetingStatus.transcribing || status == MeetingStatus.analyzing;

  bool isStalled(DateTime now) {
    if (!isProcessing) return false;
    final last = updatedAt ?? createdAt;
    return now.difference(last) > stalledAfter;
  }

  String get formattedDate {
    final local = createdAt.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  Meeting copyWith({
    String? title,
    List<AgendaItem>? agendaItems,
    String? participants,
    String? place,
    String? host,
    String? recorder,
    Map<String, String>? hwpExtra,
  }) => Meeting(
    id: id,
    title: title ?? this.title,
    status: status,
    progress: progress,
    error: error,
    templateId: templateId,
    sectionTitles: sectionTitles,
    audioFileName: audioFileName,
    durationSec: durationSec,
    rawText: rawText,
    participants: participants ?? this.participants,
    place: place ?? this.place,
    host: host ?? this.host,
    recorder: recorder ?? this.recorder,
    hwpExtra: hwpExtra ?? this.hwpExtra,
    timings: timings,
    processing: processing,
    createdAt: createdAt,
    updatedAt: updatedAt,
    agendaItems: agendaItems ?? this.agendaItems,
  );
}

class AgendaItem {
  final String id;
  final String agenda;
  final int order;
  final String? content;
  final List<String> discussions;
  final List<String> speakerPoints;
  final String? decision;
  final List<String> completedItems;
  final List<String> actionItems;
  final List<bool> actionChecked;

  /// 할 일을 체크한 시각(밀리초). 0이면 체크 안 했거나 기록 전에 체크한 것.
  final List<int> actionCheckedAt;

  AgendaItem({
    this.id = '',
    required this.agenda,
    required this.order,
    this.content,
    this.discussions = const [],
    this.speakerPoints = const [],
    this.decision,
    this.completedItems = const [],
    this.actionItems = const [],
    this.actionChecked = const [],
    this.actionCheckedAt = const [],
  });

  factory AgendaItem.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return AgendaItem(
      id: doc.id,
      agenda: d['agenda'] as String? ?? '',
      order: d['order'] as int? ?? 0,
      // 예전 회의록 본문에 섞인 할 일·한 일 줄은 읽을 때 뺀다(저장된 값은 그대로).
      content: stripTaskText(d['content'] as String?, []),
      discussions: stripTaskLines(strList(d['discussions']), []),
      speakerPoints: stripTaskLines(strList(d['speakerPoints']), []),
      decision: stripTaskText(d['decision'] as String?, []),
      completedItems: strList(d['completedItems']),
      actionItems: strList(d['actionItems']),
      actionChecked: d['actionChecked'] is List
          ? (d['actionChecked'] as List).map((e) => e == true).toList()
          : const [],
      actionCheckedAt: d['actionCheckedAt'] is List
          ? (d['actionCheckedAt'] as List)
                .map((e) => e is num ? e.toInt() : 0)
                .toList()
          : const [],
    );
  }

  Map<String, dynamic> toFirestore() => {
    'agenda': agenda,
    'order': order,
    'content': content,
    'discussions': discussions,
    'speakerPoints': speakerPoints,
    'decision': decision,
    'completedItems': completedItems,
    'actionItems': actionItems,
    'actionChecked': actionChecked,
    'actionCheckedAt': actionCheckedAt,
  };

  // index 위치의 할 일이 체크됐는지 (배열이 짧으면 false)
  bool isActionChecked(int index) =>
      index < actionChecked.length && actionChecked[index];

  /// index 위치의 할 일을 체크한 시각(모르면 null).
  DateTime? actionCheckedTime(int index) {
    if (!isActionChecked(index) || index >= actionCheckedAt.length) return null;
    final ms = actionCheckedAt[index];
    return ms > 0 ? DateTime.fromMillisecondsSinceEpoch(ms) : null;
  }

  AgendaItem copyWith({
    List<String>? actionItems,
    List<bool>? actionChecked,
    List<int>? actionCheckedAt,
  }) => AgendaItem(
    id: id,
    agenda: agenda,
    order: order,
    content: content,
    discussions: discussions,
    speakerPoints: speakerPoints,
    decision: decision,
    completedItems: completedItems,
    actionItems: actionItems ?? this.actionItems,
    actionChecked: actionChecked ?? this.actionChecked,
    actionCheckedAt: actionCheckedAt ?? this.actionCheckedAt,
  );
}

/// Firestore 배열 필드를 문자열 목록으로. 배열이 아니면 빈 목록, null 항목은 버린다.
List<String> strList(dynamic v) => v is List
    ? v.where((e) => e != null).map((e) => e.toString()).toList()
    : const [];

final _agendaPrefix = RegExp(
  r'^\s*(?:\[\s*안건\s*\d+\s*\]|안건\s*\d+\s*[:：.)\-–—]?|\d+\s*[.)])\s*(\S.*?)\s*$',
);

/// AI가 안건 제목 앞에 붙이는 "안건 1:", "1." 같은 번호 머리말을 뗀다.
/// 화면이 번호를 따로 매기므로 겹치지 않게 한다. 머리말만 있으면 그대로 둔다.
String cleanAgendaTitle(String raw) =>
    _agendaPrefix.firstMatch(raw)?.group(1) ?? raw.trim();

// 빈 제목은 '기타'로 보내는 기존 규칙을 따르므로 채우지 않는다.
final _placeholderTitle = RegExp(r'^\s*(?:안건\s*\d*|\d+)\s*$');
final _sentenceEnd = RegExp(r'[.!?。\n]');
const _maxDerivedTitle = 30;

/// 화면에 보일 안건 제목. AI가 "안건 2"처럼 번호뿐인 제목을 주면
/// 요약 → 결론 → 첫 논의 내용의 첫 문장으로 제목을 만든다. 재료가 없으면 원래 제목.
String agendaTitleOf(AgendaItem item) {
  final cleaned = cleanAgendaTitle(item.agenda);
  if (!_placeholderTitle.hasMatch(cleaned)) return cleaned;
  final source =
      [
            item.content,
            item.decision,
            item.discussions.isEmpty ? null : item.discussions.first,
          ]
          .map((t) => t?.trim() ?? '')
          .firstWhere((t) => t.isNotEmpty, orElse: () => '');
  if (source.isEmpty) return cleaned;
  final first = source.split(_sentenceEnd).first.trim();
  final sentence = first.isEmpty ? source : first;
  return sentence.length > _maxDerivedTitle
      ? '${sentence.substring(0, _maxDerivedTitle)}…'
      : sentence;
}

String _secLabel(int s) => s < 60 ? '$s초' : '${s ~/ 60}분 ${s % 60}초';

/// "처리 시간: 받아쓰기 1분 20초(조각 4개) · 정리 35초". 기록이 없으면 null.
String? processingTimeLabel(Map<String, int> t) {
  final parts = [
    if (t['transcribeSec'] case final s?)
      '받아쓰기 ${_secLabel(s)}${t['chunks'] == null ? '' : '(조각 ${t['chunks']}개)'}',
    if (t['analyzeSec'] case final s?) '정리 ${_secLabel(s)}',
  ];
  return parts.isEmpty ? null : '처리 시간: ${parts.join(' · ')}';
}

/// "정리: Claude(빠른 모드) · 음성: Opus 압축". 기록이 없으면 null.
String? processingInfoLabel(Map<String, String> p) {
  const analyzers = {
    'claude-fast': 'Claude(빠른 모드)',
    'claude': 'Claude',
    'gemini': 'Gemini',
  };
  const audios = {'opus': 'Opus 압축', 'wav': 'WAV', 'original': '원본 파일'};
  final parts = [
    if (p['analyzer'] case final a?) '정리: ${analyzers[a] ?? a}',
    if (p['audio'] case final a? when a.isNotEmpty)
      '음성: ${a.split('+').map((x) => audios[x] ?? x).join('·')}',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}
