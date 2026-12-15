import 'package:cloud_firestore/cloud_firestore.dart';

import '../../meeting/model/meeting_model.dart' show strList;

const defaultMeetingTemplateName = '기본 회의록 양식';

/// 내장 양식: 앱 개발 동아리 '버서커' 회의록(HWP 양식 web/hwp/berserker-form.hwp).
const berserkerTemplateId = 'berserker';
const berserkerTemplateName = '버서커 회의록 양식';

/// 회의의 sectionTitles에 넣어 버서커 양식으로 정리하라고 알리는 표시.
/// 칸 제목이 아니므로 화면의 회의록 구성에는 나오지 않는다.
const berserkerFormMarker = '@양식:버서커';

/// 버서커 양식에서 안건과 따로 모으는 칸.
const berserkerFacilityTitle = '시설과의 협의사항';
const berserkerNoticeTitle = '기타 / 알림';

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
