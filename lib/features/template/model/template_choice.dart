// v7 (2026-12-16): 새 파일. 양식 하나를 고르면 회의에 들어갈 값(안건 칸·참석자 등)을 정한다.
//   올릴 때 고르는 곳(홈)과 정리한 뒤 바꾸는 곳(회의록)이 같은 규칙을 쓴다.
import 'template_model.dart';

/// 양식 id → 이름. ''은 기본 양식.
Map<String, String> templateOptions(List<Template> templates) => {
  '': defaultMeetingTemplateName,
  berserkerTemplateId: berserkerTemplateName,
  for (final t in templates) t.id: t.name,
};

typedef TemplateChoice = ({
  String? id,
  String name,
  List<String> sections,
  List<String> participants,
  Template? template,
});

/// [id] 양식을 골랐을 때의 값. 없는 양식이면 null.
TemplateChoice? templateChoice(String id, List<Template> templates) {
  if (id.isEmpty) {
    return (
      id: null,
      name: defaultMeetingTemplateName,
      sections: const <String>[],
      participants: const <String>[],
      template: null,
    );
  }
  if (id == berserkerTemplateId) {
    return (
      id: berserkerTemplateId,
      name: berserkerTemplateName,
      sections: const [berserkerFormMarker],
      participants: const <String>[],
      template: null,
    );
  }
  for (final t in templates) {
    if (t.id != id) continue;
    return (
      id: t.id,
      name: t.name,
      // HWP 양식(올린 양식)은 안건을 자유롭게 정리하고 알림만 따로 모은다.
      sections: t.hasHwpForm && t.agendaItems.isEmpty
          ? const [berserkerFormMarker]
          : t.agendaItems,
      participants: t.participants,
      template: t,
    );
  }
  return null;
}

/// 정리 양식을 기억하는 키(다음 회의도 이 양식으로 정리한다).
const defaultTemplatePrefKey = 'meetdocs_default_template';
