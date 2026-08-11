import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../model/template_model.dart';
import '../../meeting/provider/meeting_provider.dart';
import '../../../core/constants/api_constants.dart';

// 템플릿 목록.
// AsyncNotifier인 이유: 삭제를 서버 재조회 없이 목록에 즉시 반영하기 위해
// state를 직접 써야 한다(FutureProvider는 invalidate로만 갱신 가능).
class TemplatesNotifier extends AsyncNotifier<List<Template>> {
  @override
  Future<List<Template>> build() async {
    final dio = ref.read(dioProvider);
    final response = await dio.get(ApiConstants.templates);
    return (response.data as List).map((e) => Template.fromJson(e)).toList();
  }

  // 삭제한 템플릿을 목록에서 즉시 제거(낙관적 업데이트)
  void optimisticRemove(int templateId) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData([
      for (final t in current)
        if (t.templateId != templateId) t,
    ]);
  }
}

final templatesProvider =
    AsyncNotifierProvider<TemplatesNotifier, List<Template>>(
      TemplatesNotifier.new,
    );

// 단일 템플릿 상세 (agenda 화면에서 불러올 때 사용)
final templateDetailProvider = FutureProvider.family<Template, int>((
  ref,
  templateId,
) async {
  final dio = ref.read(dioProvider);
  final response = await dio.get(ApiConstants.template(templateId));
  return Template.fromJson(response.data);
});

// 템플릿 생성
final createTemplateProvider = Provider((ref) {
  final dio = ref.read(dioProvider);
  return (
    String name,
    String? description,
    List<String> agendaItems,
    List<String> participants,
  ) async {
    final response = await dio.post(
      ApiConstants.templates,
      data: {
        'name': name,
        'description': description,
        'agenda_items': agendaItems,
        'participants': participants,
      },
    );
    return Template.fromJson(response.data);
  };
});

// 템플릿 삭제
final deleteTemplateProvider = Provider((ref) {
  final dio = ref.read(dioProvider);
  return (int templateId) async {
    await dio.delete(ApiConstants.template(templateId));
  };
});
