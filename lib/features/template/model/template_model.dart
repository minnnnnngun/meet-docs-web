import 'package:cloud_firestore/cloud_firestore.dart';

import '../../meeting/model/meeting_model.dart' show strList;

const defaultMeetingTemplateName = '기본 회의록 양식';

class Template {
  final String id;
  final String name;
  final String? description;
  final List<String> agendaItems;
  final List<String> participants;

  /// 사용자가 마크다운으로 직접 쓴 양식(없으면 기본 양식 + 참석자 템플릿).
  final String? markdown;
  final DateTime? createdAt;

  Template({
    required this.id,
    required this.name,
    this.description,
    this.agendaItems = const [],
    this.participants = const [],
    this.markdown,
    this.createdAt,
  });

  factory Template.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Template(
      id: doc.id,
      name: d['name'] as String? ?? '',
      description: d['description'] as String?,
      agendaItems: strList(
        d['agendaItems'],
      ).where((e) => e.trim().isNotEmpty).toList(),
      participants: strList(
        d['participants'],
      ).where((e) => e.trim().isNotEmpty).toList(),
      markdown: d['markdown'] as String?,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
