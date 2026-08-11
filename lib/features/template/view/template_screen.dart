import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/widgets/sidebar.dart';
import '../../../shared/widgets/app_modal.dart';
import '../model/template_model.dart';
import '../provider/template_provider.dart';
import '../../../core/network/error_message.dart';

const _primary = Color(0xFF378ADD);

class TemplateScreen extends ConsumerWidget {
  const TemplateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templatesAsync = ref.watch(templatesProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: Row(
        children: [
          const Sidebar(),
          const VerticalDivider(width: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 페이지 헤더
                  const Text(
                    '회의 템플릿',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '자주 여는 회의의 안건과 참석자를 템플릿으로 저장해두고 빠르게 시작하세요',
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 32),

                  // 섹션 1 — 안건 템플릿
                  _SectionHeader(
                    title: '안건 템플릿',
                    subtitle: '회의 시작 시 안건·참석자를 미리 채워줍니다',
                    buttonIcon: Icons.add,
                    buttonLabel: '새 안건 템플릿',
                    onPressed: () => _openForm(context, ref),
                  ),
                  const SizedBox(height: 16),
                  templatesAsync.when(
                    data: (templates) => templates.isEmpty
                        ? _EmptyState(onCreate: () => _openForm(context, ref))
                        : Wrap(
                            spacing: 20,
                            runSpacing: 20,
                            children: templates
                                .map((t) => _TemplateCard(template: t))
                                .toList(),
                          ),
                    loading: () => const Padding(
                      padding: EdgeInsets.only(top: 40),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (e, _) => Padding(
                      padding: const EdgeInsets.only(top: 40),
                      child: Text(
                        '불러오기 실패: ${friendlyError(e)}',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                    ),
                  ),

                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openForm(BuildContext context, WidgetRef ref) {
    showAppModal(
      context: context,
      builder: (_) => const TemplateFormDialog(),
    );
  }

}

// ---------------------------------------------------------------------------
// 섹션 헤더 (제목 + 설명 + 액션 버튼)
// ---------------------------------------------------------------------------
class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData buttonIcon;
  final String buttonLabel;
  final VoidCallback onPressed;

  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.buttonIcon,
    required this.buttonLabel,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 13, color: Colors.grey[500]),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        ElevatedButton.icon(
          onPressed: onPressed,
          icon: Icon(buttonIcon, size: 18),
          label: Text(buttonLabel),
          style: ElevatedButton.styleFrom(
            backgroundColor: _primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 안건 템플릿 카드
// ---------------------------------------------------------------------------
class _TemplateCard extends ConsumerWidget {
  final Template template;

  const _TemplateCard({required this.template});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      width: 340,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 제목 + 삭제
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  template.name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              InkWell(
                onTap: () => _confirmDelete(context, ref),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: Colors.grey[400],
                  ),
                ),
              ),
            ],
          ),

          if (template.description != null &&
              template.description!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              template.description!,
              style: TextStyle(fontSize: 13, color: Colors.grey[600]),
            ),
          ],

          const SizedBox(height: 16),

          // 안건 개수 배지
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFE6F1FB),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '안건 ${template.agendaItems.length}개',
              style: const TextStyle(
                fontSize: 11,
                color: _primary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),

          const SizedBox(height: 12),

          // 안건 목록 (최대 4개 미리보기)
          ...template.agendaItems.take(4).map(
                (a) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 6, right: 8),
                        child: Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey[400],
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          a,
                          style: const TextStyle(fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          if (template.agendaItems.length > 4)
            Text(
              '외 ${template.agendaItems.length - 4}개',
              style: TextStyle(fontSize: 12, color: Colors.grey[500]),
            ),

          // 참석자
          if (template.participantList.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.people_outline, size: 14, color: Colors.grey[500]),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    template.participantList.join(', '),
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 16),

          // 이 템플릿으로 시작
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () =>
                  context.go('/agenda?template=${template.templateId}'),
              icon: const Icon(Icons.play_arrow, size: 16),
              label: const Text('이 템플릿으로 시작'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _primary,
                side: const BorderSide(color: _primary),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmModal(
      context,
      title: '템플릿 삭제',
      message: "'${template.name}' 템플릿을 삭제할까요? 되돌릴 수 없어요.",
      confirmLabel: '삭제',
      danger: true,
    );

    if (ok != true) return;

    // 목록에서 먼저 지운다(낙관적 업데이트). invalidate로 재조회해서 지우면
    // 재조회가 끝날 때까지 지운 카드가 그대로 남아 보인다.
    ref.read(templatesProvider.notifier).optimisticRemove(template.templateId);

    try {
      await ref.read(deleteTemplateProvider)(template.templateId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('템플릿을 삭제했어요')),
        );
      }
    } catch (e) {
      ref.invalidate(templatesProvider); // 낙관적 삭제 되돌리기
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('삭제 실패: ${friendlyError(e)}')));
      }
    }
  }
}


// ---------------------------------------------------------------------------
// 빈 상태 — 안건 템플릿
// ---------------------------------------------------------------------------
class _EmptyState extends StatelessWidget {
  final VoidCallback onCreate;

  const _EmptyState({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        children: [
          Icon(Icons.dashboard_customize_outlined,
              size: 44, color: Colors.grey[300]),
          const SizedBox(height: 14),
          Text(
            '아직 저장된 안건 템플릿이 없어요',
            style: TextStyle(fontSize: 15, color: Colors.grey[600]),
          ),
          const SizedBox(height: 4),
          Text(
            '자주 쓰는 안건 구성을 템플릿으로 만들어보세요',
            style: TextStyle(fontSize: 13, color: Colors.grey[400]),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add, size: 16),
            label: const Text('새 안건 템플릿'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _primary,
              side: const BorderSide(color: _primary),
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


// ---------------------------------------------------------------------------
// 안건 템플릿 생성 다이얼로그
// ---------------------------------------------------------------------------
class TemplateFormDialog extends ConsumerStatefulWidget {
  const TemplateFormDialog({super.key});

  @override
  ConsumerState<TemplateFormDialog> createState() => _TemplateFormDialogState();
}

class _TemplateFormDialogState extends ConsumerState<TemplateFormDialog> {
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _participantController = TextEditingController();
  final List<TextEditingController> _agendaControllers = [
    TextEditingController(),
  ];
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _participantController.dispose();
    for (final c in _agendaControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _addAgenda() {
    setState(() => _agendaControllers.add(TextEditingController()));
  }

  void _removeAgenda(int index) {
    setState(() {
      _agendaControllers[index].dispose();
      _agendaControllers.removeAt(index);
    });
  }

  Future<void> _save() async {
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('템플릿 이름을 입력해주세요')));
      return;
    }

    final agendas = _agendaControllers
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();

    if (agendas.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('안건을 최소 1개 입력해주세요')));
      return;
    }

    final participants = _participantController.text
        .split(',')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    setState(() => _isSaving = true);

    try {
      await ref.read(createTemplateProvider)(
        _nameController.text.trim(),
        _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        agendas,
        participants,
      );
      ref.invalidate(templatesProvider);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('템플릿을 저장했어요')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('저장 실패: ${friendlyError(e)}')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppModal(
      title: '새 안건 템플릿',
      subtitle: '자주 여는 회의의 안건과 참석자를 미리 저장해두세요.',
      icon: Icons.dashboard_customize_outlined,
      width: 520,
      maxHeight: 680,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppModalLabel('템플릿 이름'),
          const SizedBox(height: 8),
          TextField(
            controller: _nameController,
            autofocus: true,
            style: const TextStyle(fontSize: 14),
            decoration: appModalField(hintText: '예) 주간 스프린트 회의'),
          ),
          const SizedBox(height: 18),

          const AppModalLabel('설명', optional: true),
          const SizedBox(height: 8),
          TextField(
            controller: _descriptionController,
            style: const TextStyle(fontSize: 14),
            decoration: appModalField(hintText: '템플릿 용도를 간단히 적어주세요'),
          ),
          const SizedBox(height: 18),

          const AppModalLabel('참석자', optional: true),
          const SizedBox(height: 8),
          TextField(
            controller: _participantController,
            style: const TextStyle(fontSize: 14),
            decoration: appModalField(hintText: '쉼표로 구분 (예: 홍길동, 김철수)'),
          ),
          const SizedBox(height: 18),

          const AppModalLabel('안건'),
          const SizedBox(height: 10),
          ..._agendaControllers.asMap().entries.map((entry) {
            final idx = entry.key;
            final controller = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      style: const TextStyle(fontSize: 14),
                      decoration: appModalField(hintText: '안건 ${idx + 1}'),
                    ),
                  ),
                  if (_agendaControllers.length > 1) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      onPressed: () => _removeAgenda(idx),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      color: Colors.grey[500],
                      hoverColor: const Color(0xFFFBE9E9),
                      splashRadius: 18,
                      tooltip: '안건 삭제',
                    ),
                  ],
                ],
              ),
            );
          }),
          const SizedBox(height: 4),
          _AddAgendaButton(onTap: _addAgenda),
        ],
      ),
      actions: [
        AppModalButton.secondary(
          label: '취소',
          onPressed: _isSaving ? null : () => Navigator.pop(context),
        ),
        AppModalButton(
          label: '저장',
          loading: _isSaving,
          onPressed: _isSaving ? null : _save,
        ),
      ],
    );
  }

}

// 안건 입력란을 한 줄 더 추가하는 점선 버튼
class _AddAgendaButton extends StatefulWidget {
  final VoidCallback onTap;

  const _AddAgendaButton({required this.onTap});

  @override
  State<_AddAgendaButton> createState() => _AddAgendaButtonState();
}

class _AddAgendaButtonState extends State<_AddAgendaButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 44,
          width: double.infinity,
          decoration: BoxDecoration(
            color: _hovered ? const Color(0xFFE6F1FB) : const Color(0xFFF7F9FB),
            border: Border.all(color: _hovered ? _primary : const Color(0xFFE6E8EC)),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_rounded, size: 17, color: _primary),
              const SizedBox(width: 6),
              const Text(
                '안건 추가',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: _primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
