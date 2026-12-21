// v13 (2026-12-21): hwpDefaults — HWP '직접 적기' 칸에 미리 적어 둔 글.
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../meeting/model/meeting_model.dart' show strList;
import 'hwp_form.dart';

const defaultMeetingTemplateName = '기본 회의록 양식';

/// 내장 양식: 앱 개발 동아리 '버서커' 회의록(HWP 양식 web/hwp/berserker-form.hwp).
const berserkerTemplateId = 'berserker';
const berserkerTemplateName = '버서커 회의록 양식';

/// 회의의 sectionTitles에 넣어 HWP 양식(버서커·사용자 HWP)에 맞게 정리하라고 알리는 표시.
/// 이미 저장된 회의와 맞추려고 값은 그대로 둔다.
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

  /// 사용자가 올린 HWP 양식 파일(없으면 내장 버서커 양식으로 내보낸다).
  final Uint8List? hwpForm;

  /// HWP 양식의 칸 이름 → 채울 내용.
  final Map<String, HwpFieldKind> hwpFields;

  /// 이 템플릿으로 만든 회의에 미리 넣을 장소·진행자·기록자(HWP 칸).
  final String? place;
  final String? host;
  final String? recorder;

  /// HWP 양식에서 사람이 적는 칸(직접 적기)에 미리 적어 둔 글: 칸 이름 → 글.
  final Map<String, String> hwpDefaults;
  final DateTime? createdAt;

  Template({
    required this.id,
    required this.name,
    this.description,
    this.agendaItems = const [],
    this.participants = const [],
    this.markdown,
    this.hwpForm,
    this.hwpFields = const {},
    this.place,
    this.host,
    this.recorder,
    this.hwpDefaults = const {},
    this.createdAt,
  });

  bool get hasHwpForm => hwpForm != null && hwpForm!.isNotEmpty;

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
      place: d['place'] as String?,
      host: d['host'] as String?,
      recorder: d['recorder'] as String?,
      hwpForm: switch (d['hwpForm']) {
        final Blob b => b.bytes,
        _ => null,
      },
      hwpFields: {
        if (d['hwpFields'] case final Map<String, dynamic> m)
          for (final e in m.entries)
            e.key: HwpFieldKind.fromName(e.value?.toString()),
      },
      hwpDefaults: {
        if (d['hwpDefaults'] case final Map<String, dynamic> m)
          for (final e in m.entries)
            if (e.value is String) e.key: e.value as String,
      },
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
