import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/widgets/sidebar.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../meeting/model/meeting_minutes_layout.dart';
import '../model/template_model.dart';
import '../provider/template_provider.dart';
import '../../../core/network/error_message.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../shared/widgets/async_views.dart';

class TemplateScreen extends ConsumerWidget {
  const TemplateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templatesAsync = ref.watch(templatesProvider);

    final textTheme = Theme.of(context).textTheme;

    return WorkspaceScaffold(
      title: '회의 템플릿',
      body: SingleChildScrollView(
        child: WorkspacePage(
          maxWidth: 1080,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '회의 템플릿',
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '음성 파일을 정리할 회의록의 구성과 섹션을 선택하세요.',
                style: textTheme.bodyMedium?.copyWith(
                  color: WorkspaceColors.muted,
                ),
              ),
              const SizedBox(height: 24),
              const _DefaultTemplateCard(),
              const SizedBox(height: 28),
              OverflowBar(
                alignment: MainAxisAlignment.spaceBetween,
                overflowAlignment: OverflowBarAlignment.start,
                spacing: 16,
                overflowSpacing: 10,
                children: [
                  Semantics(
                    header: true,
                    child: Text('사용자 템플릿', style: textTheme.titleLarge),
                  ),
                  FilledButton.icon(
                    onPressed: () => _openForm(context),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text('템플릿 추가'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              templatesAsync.when(
                data: (templates) => templates.isEmpty
                    ? const _EmptyState()
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          const spacing = 16.0;
                          final width = constraints.maxWidth;
                          final columns = width >= 1010
                              ? 3
                              : (width >= 640 ? 2 : 1);
                          final cardWidth =
                              (width - spacing * (columns - 1)) / columns;
                          return Wrap(
                            spacing: spacing,
                            runSpacing: spacing,
                            children: [
                              for (final template in templates)
                                SizedBox(
                                  width: cardWidth,
                                  child: _TemplateCard(template: template),
                                ),
                            ],
                          );
                        },
                      ),
                loading: () => const Padding(
                  padding: EdgeInsets.all(32),
                  child: LoadingView(),
                ),
                error: (error, _) => ErrorRetryView(
                  error: error,
                  onRetry: () => ref.invalidate(templatesProvider),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openForm(BuildContext context) {
    showAppModal(context: context, builder: (_) => const TemplateFormDialog());
  }
}

class _DefaultTemplateCard extends StatelessWidget {
  const _DefaultTemplateCard();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      color: WorkspaceColors.primarySoft,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.article_outlined,
                    color: WorkspaceColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    defaultMeetingTemplateName,
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '별도 선택 없이 적용됩니다. 회의 안건, 안건 1~3의 결론, 기타 순서로 정리합니다.',
              style: textTheme.bodyMedium?.copyWith(
                color: WorkspaceColors.muted,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => context.go('/'),
                  icon: const Icon(Icons.upload_file_outlined, size: 18),
                  label: const Text('기본 양식으로 시작'),
                ),
                TextButton.icon(
                  onPressed: () => _showPreview(context),
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('양식 보기'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showPreview(BuildContext context) {
    showAppModal(
      context: context,
      builder: (context) => AppModal(
        title: '기본 마크다운 양식',
        icon: Icons.article_outlined,
        content: SelectableText(MeetingMinutesLayout(const []).toMarkdown()),
        actions: [
          AppModalButton(
            label: '닫기',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _TemplateCard extends ConsumerWidget {
  final Template template;

  const _TemplateCard({required this.template});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 제목 + 삭제
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.space_dashboard_outlined,
                  size: 20,
                  color: WorkspaceColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(template.name, style: textTheme.titleMedium),
                ),
                IconButton(
                  onPressed: () => _confirmDelete(context, ref),
                  icon: const Icon(Icons.delete_outline, size: 20),
                  color: Theme.of(context).colorScheme.error,
                  tooltip: '템플릿 삭제',
                ),
              ],
            ),

            if (template.description != null &&
                template.description!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                template.description!,
                style: TextStyle(fontSize: 13, color: WorkspaceColors.muted),
              ),
            ],

            const SizedBox(height: 16),

            // 섹션 구성
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: WorkspaceColors.primarySoft,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                template.agendaItems.isEmpty
                    ? '회의 안건 · 안건 1~3 · 결론 · 기타'
                    : '섹션 ${template.agendaItems.length}개',
                style: const TextStyle(
                  fontSize: 11,
                  color: WorkspaceColors.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

            const SizedBox(height: 12),

            // 안건 목록 (최대 4개 미리보기)
            ...template.agendaItems
                .take(4)
                .map(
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
                              color: WorkspaceColors.muted,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            a,
                            style: const TextStyle(fontSize: 13),
                            maxLines: 2,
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
                style: TextStyle(fontSize: 12, color: WorkspaceColors.muted),
              ),

            // 참석자
            if (template.participants.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.people_outline,
                    size: 14,
                    color: WorkspaceColors.muted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      template.participants.join(', '),
                      style: TextStyle(
                        fontSize: 12,
                        color: WorkspaceColors.muted,
                      ),
                      maxLines: 2,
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
                onPressed: () => context.go('/?template=${template.id}'),
                icon: const Icon(Icons.upload_file_outlined, size: 16),
                label: const Text('템플릿 사용'),
              ),
            ),
          ],
        ),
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

    try {
      await ref.read(templateRepositoryProvider).delete(template.id);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('템플릿을 삭제했어요')));
      }
    } catch (e) {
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
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          children: [
            Icon(
              Icons.space_dashboard_outlined,
              size: 32,
              color: WorkspaceColors.primary,
            ),
            SizedBox(height: 12),
            Text('저장된 사용자 템플릿이 없습니다.', textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 템플릿 추가 — 양식은 기본 회의록 양식으로 고정, 참석자만 입력
// ---------------------------------------------------------------------------

/// 참석자로 템플릿 이름을 만든다(드롭다운에서 구분용).
String fixedTemplateName(List<String> participants) {
  final first = participants.first;
  final rest = participants.length - 1;
  return rest == 0 ? '회의록 · $first' : '회의록 · $first 외 $rest명';
}

class TemplateFormDialog extends ConsumerStatefulWidget {
  const TemplateFormDialog({super.key});

  @override
  ConsumerState<TemplateFormDialog> createState() => _TemplateFormDialogState();
}

class _TemplateFormDialogState extends ConsumerState<TemplateFormDialog> {
  final _participantController = TextEditingController();
  bool _isSaving = false;
  String? _formError;

  @override
  void dispose() {
    _participantController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final participants = _participantController.text
        .split(',')
        .map((p) => p.trim().replaceAll(RegExp(r'\s+'), ' '))
        .where((p) => p.isNotEmpty)
        .toList();
    if (participants.isEmpty) {
      setState(() => _formError = '참석자를 한 명 이상 입력해 주세요.');
      return;
    }

    setState(() {
      _formError = null;
      _isSaving = true;
    });
    try {
      await ref
          .read(templateRepositoryProvider)
          .create(
            name: fixedTemplateName(participants),
            agendaItems: const [],
            participants: participants,
          );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('템플릿을 저장했어요')));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _formError = '템플릿을 저장하지 못했습니다. ${friendlyError(e)}');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppModal(
      title: '템플릿 추가',
      subtitle: '양식은 고정이며 참석자만 입력합니다.',
      icon: Icons.dashboard_customize_outlined,
      width: 520,
      maxHeight: 680,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppModalLabel('참석자'),
          const SizedBox(height: 8),
          TextField(
            controller: _participantController,
            autofocus: true,
            style: const TextStyle(fontSize: 14),
            decoration: appModalField(hintText: '쉼표로 구분 (예: 홍길동, 김철수)'),
            onSubmitted: (_) => _isSaving ? null : _save(),
          ),
          const SizedBox(height: 18),
          const AppModalLabel('회의록 양식 (고정)'),
          const SizedBox(height: 8),
          const _FixedLayoutPreview(),
          if (_formError case final error?) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ],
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

/// 고정 양식(기본 회의록 양식) 미리보기. 편집할 수 없다.
class _FixedLayoutPreview extends StatelessWidget {
  const _FixedLayoutPreview();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: WorkspaceColors.primarySoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        MeetingMinutesLayout(const []).toMarkdown().trim(),
        style: const TextStyle(fontSize: 13, height: 1.5),
      ),
    );
  }
}
