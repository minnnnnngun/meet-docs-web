class Meeting {
  final int meetingId;
  final String title;
  final String status;
  // 실제 변환 완료 여부: completed(완료) / processing(변환 중) / failed(실패) / pending(미완료)
  final String statusLabel;
  final DateTime createdAt;
  final int? duration;
  final String? participants;
  final String? rawText;
  final List<AgendaItem> agendaItems;

  Meeting({
    required this.meetingId,
    required this.title,
    required this.status,
    this.statusLabel = 'pending',
    required this.createdAt,
    this.duration,
    this.participants,
    this.rawText,
    this.agendaItems = const [],
  });

  factory Meeting.fromJson(Map<String, dynamic> json) {
    return Meeting(
      meetingId: json['meeting_id'],
      title: json['title'],
      status: json['status'],
      statusLabel: json['status_label'] ?? 'pending',
      createdAt: DateTime.parse(json['created_at']),
      duration: json['duration'],
      participants: json['participants'],
      rawText: json['raw_text'],
      agendaItems:
          (json['agenda_items'] as List<dynamic>?)
              ?.map((e) => AgendaItem.fromJson(e))
              .toList() ??
          [],
    );
  }

  String get formattedDate {
    final local = createdAt.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  Meeting copyWith({String? title, List<AgendaItem>? agendaItems}) => Meeting(
    meetingId: meetingId,
    title: title ?? this.title,
    status: status,
    statusLabel: statusLabel,
    createdAt: createdAt,
    duration: duration,
    participants: participants,
    rawText: rawText,
    agendaItems: agendaItems ?? this.agendaItems,
  );
}

class AgendaItem {
  final int? itemId;
  final String agenda;
  final int order;
  final String? content;
  final List<String> discussions;
  final List<String> speakerPoints;
  final String? decision;
  final List<String> completedItems;
  final List<String> actionItems;
  final List<bool> actionChecked;

  AgendaItem({
    this.itemId,
    required this.agenda,
    required this.order,
    this.content,
    this.discussions = const [],
    this.speakerPoints = const [],
    this.decision,
    this.completedItems = const [],
    this.actionItems = const [],
    this.actionChecked = const [],
  });

  static List<String> _strList(dynamic v) =>
      v is List ? v.map((e) => e.toString()).toList() : <String>[];

  static List<bool> _boolList(dynamic v) =>
      v is List ? v.map((e) => e == true).toList() : <bool>[];

  factory AgendaItem.fromJson(Map<String, dynamic> json) {
    return AgendaItem(
      itemId: json['item_id'],
      agenda: json['agenda'] ?? '',
      order: json['order'] ?? 0,
      content: json['content'],
      discussions: _strList(json['discussions']),
      speakerPoints: _strList(json['speaker_points']),
      decision: json['decision'],
      completedItems: _strList(json['completed_items']),
      actionItems: _strList(json['action_items']),
      actionChecked: _boolList(json['action_checked']),
    );
  }

  // index 위치의 할 일이 체크됐는지 (배열이 짧으면 false)
  bool isActionChecked(int index) =>
      index < actionChecked.length && actionChecked[index];

  AgendaItem copyWith({List<String>? actionItems, List<bool>? actionChecked}) =>
      AgendaItem(
        itemId: itemId,
        agenda: agenda,
        order: order,
        content: content,
        discussions: discussions,
        speakerPoints: speakerPoints,
        decision: decision,
        completedItems: completedItems,
        actionItems: actionItems ?? this.actionItems,
        actionChecked: actionChecked ?? this.actionChecked,
      );
}

class AudioFile {
  final int transcriptId;
  // 회의가 삭제되면 음성은 보존되지만 연결이 끊겨 null이 된다(고아 음성).
  final int? meetingId;
  final String audioFilePath;
  final String? customName;

  AudioFile({
    required this.transcriptId,
    required this.meetingId,
    required this.audioFilePath,
    this.customName,
  });

  factory AudioFile.fromJson(Map<String, dynamic> json) {
    return AudioFile(
      transcriptId: json['transcript_id'],
      meetingId: json['meeting_id'],
      audioFilePath: json['audio_file_path'],
      customName: json['custom_name'],
    );
  }

  String get filename => audioFilePath.split('/').last;

  // 사용자가 이름을 지정했으면 그 이름을, 아니면 파일명을 표시
  String get displayName =>
      (customName != null && customName!.trim().isNotEmpty)
          ? customName!
          : filename;

  AudioFile copyWith({String? customName}) => AudioFile(
    transcriptId: transcriptId,
    meetingId: meetingId,
    audioFilePath: audioFilePath,
    customName: customName ?? this.customName,
  );
}
