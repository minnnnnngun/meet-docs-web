// v13 (2026-12-21): HWP 양식을 올리면 칸을 '내가 적을 칸'(입력칸)과 'AI·앱이 채울 칸'으로 바로 나눠 보여 주고,
//   종류를 바꾸면 칸이 옮겨 간다. 고정 장소·진행자·기록자·참석자 입력은 HWP 양식에서 칸에 맞춰 나온다.
//   이미 적힌 값(날짜 등)은 칸 이름에서 뺀다.
// v12 (2026-12-21): HWP 양식을 올리면 AI가 칸 이름을 읽고 칸마다 채울 내용을 고른다. 안내 글도 고쳤다.
// v6 (2026-12-16): HWP 양식 안내를 넓힌 양식(아래 칸, {{ }} 자리 표시)에 맞게 고쳤다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/widgets/sidebar.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../glossary/glossary_card.dart';
import 'dart:typed_data';

import '../../../core/utils/web_file_picker.dart';
import '../../meeting/export/hwp_filler.dart';
import '../model/hwp_form.dart';
import '../model/hwp_kind_ai.dart';
import '../../processing/processing_provider.dart';
import '../model/template_model.dart';
import '../model/markdown_template.dart';
import 'minutes_layout_preview.dart';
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
              const SizedBox(height: 16),
              const _BerserkerTemplateCard(),
              const SizedBox(height: 16),
              const GlossaryCard(),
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
                Padding(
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
        width: 560,
        content: const MinutesLayoutPreview(),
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

/// 내장 양식: 동아리 '버서커' 회의록(한글 HWP 양식 그대로 내보낼 수 있다).
class _BerserkerTemplateCard extends StatelessWidget {
  const _BerserkerTemplateCard();

  static const _fields = [
    '일시',
    '참석자',
    '안건',
    '회의 내용',
    berserkerFacilityTitle,
    berserkerNoticeTitle,
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.grid_on_outlined,
                    color: WorkspaceColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    berserkerTemplateName,
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '앱 개발 동아리 ‘버서커’ 회의록 한글 양식입니다. 기타·알림을 따로 모으고, 시설과의 협의사항에는 '
              '안건 1~3을 정리한 문장을 넣어요. 회의록 화면의 ‘한글(HWP) 다운로드’로 이 양식 그대로 내려받을 수 있어요.',
              style: textTheme.bodyMedium?.copyWith(
                color: WorkspaceColors.muted,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in _fields)
                  Chip(label: Text(f), visualDensity: VisualDensity.compact),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => context.go('/?template=$berserkerTemplateId'),
              icon: const Icon(Icons.upload_file_outlined, size: 18),
              label: const Text('이 양식으로 시작'),
            ),
          ],
        ),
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
                Icon(
                  Icons.space_dashboard_outlined,
                  size: 20,
                  color: WorkspaceColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(template.name, style: textTheme.titleMedium),
                ),
                IconButton(
                  key: ValueKey('template-edit-${template.id}'),
                  onPressed: () => showAppModal(
                    context: context,
                    builder: (_) => TemplateFormDialog(editing: template),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  tooltip: '템플릿 수정',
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
                template.hasHwpForm
                    ? '한글(HWP) 양식 · 칸 ${template.hwpFields.values.where((k) => k != HwpFieldKind.none).length}개'
                    : template.agendaItems.isEmpty
                    ? '회의 안건 · 안건 1~3 · 결론 · 기타'
                    : template.markdown != null
                    ? '마크다운 양식 · 칸 ${template.agendaItems.length}개'
                    : '섹션 ${template.agendaItems.length}개',
                style: TextStyle(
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
            if (template.hasHwpForm)
              for (final e
                  in template.hwpFields.entries
                      .where((e) => e.value != HwpFieldKind.none)
                      .take(4))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '${e.key} → ${e.value.label}',
                    style: const TextStyle(fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
    return Card(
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

enum _FormMode { basic, markdown, hwp }

class TemplateFormDialog extends ConsumerStatefulWidget {
  const TemplateFormDialog({super.key, this.editing});

  /// 고칠 템플릿. 없으면 새로 만든다.
  final Template? editing;

  @override
  ConsumerState<TemplateFormDialog> createState() => _TemplateFormDialogState();
}

class _TemplateFormDialogState extends ConsumerState<TemplateFormDialog> {
  final _participantController = TextEditingController();
  final _nameController = TextEditingController();
  final _placeController = TextEditingController();
  final _hostController = TextEditingController();
  final _recorderController = TextEditingController();
  final _markdownController = TextEditingController(
    text: markdownTemplateExample,
  );
  bool _isSaving = false;
  _FormMode _mode = _FormMode.basic;
  bool get _markdownMode => _mode == _FormMode.markdown;
  String? _formError;

  // HWP 양식
  Uint8List? _hwpBytes;
  String? _hwpFileName;
  bool _hwpScanning = false;

  /// AI가 칸 이름을 읽고 채울 내용을 고르는 중.
  bool _hwpClassifying = false;
  Map<String, HwpFieldKind> _hwpFields = {};

  /// '직접 적기' 칸에 미리 적어 둘 글.
  final Map<String, TextEditingController> _hwpDefaultControllers = {};

  Future<void> _pickHwp() async {
    final file = await pickFile(const ['hwp']);
    if (file == null || !mounted) return;
    if (file.bytes.length > maxHwpFormBytes) {
      setState(
        () => _formError =
            'HWP 파일이 너무 커요. ${maxHwpFormBytes ~/ 1024}KB 이하 양식을 올려 주세요.',
      );
      return;
    }
    setState(() {
      _hwpScanning = true;
      _formError = null;
    });
    try {
      // 이미 적힌 값(날짜·시간 등)은 칸 이름이 아니므로 뺀다.
      final labels = [
        for (final l in await scanHwpForm(file.bytes))
          if (!looksLikeFilledValue(l)) l,
      ];
      if (!mounted) return;
      if (labels.isEmpty) {
        setState(
          () => _formError =
              '양식에서 채울 칸을 찾지 못했어요. 표에 칸 이름을 쓰고 그 오른쪽이나 아래 칸을 비워 두거나, '
              '채울 자리에 {{일시}}처럼 적어 주세요.',
        );
        return;
      }
      setState(() {
        _hwpBytes = file.bytes;
        _hwpFileName = file.name;
        // 먼저 단어 규칙으로 고르고, AI가 칸 이름을 읽어 다시 고른다(_classifyHwp).
        _hwpFields = {
          for (final l in labels.take(maxHwpFields)) l: guessHwpFieldKind(l),
        };
        if (_nameController.text.trim().isEmpty) {
          _nameController.text = file.name.replaceAll(
            RegExp(r'\.hwp$', caseSensitive: false),
            '',
          );
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() => _formError = 'HWP 양식을 읽지 못했어요. ${friendlyError(e)}');
      }
    } finally {
      if (mounted) setState(() => _hwpScanning = false);
    }
    if (mounted && _hwpFields.isNotEmpty) await _classifyHwp();
  }

  /// AI가 칸 이름을 읽고 칸마다 채울 내용을 고른다. 실패하면 규칙으로 고른 값을 그대로 둔다.
  Future<void> _classifyHwp() async {
    final guessed = _hwpFields;
    setState(() => _hwpClassifying = true);
    try {
      final picked = await classifyHwpFields(
        guessed,
        ref.read(jsonWriterProvider),
      ).timeout(const Duration(seconds: 60));
      // 그사이 사용자가 바꾼 칸은 그대로 둔다.
      if (mounted) {
        setState(
          () => _hwpFields = {
            for (final e in _hwpFields.entries)
              e.key: e.value == guessed[e.key] ? picked[e.key]! : e.value,
          },
        );
      }
    } catch (e) {
      debugPrint('AI 칸 고르기 실패, 규칙으로 고른 값을 씀: $e');
    } finally {
      if (mounted) setState(() => _hwpClassifying = false);
    }
  }

  @override
  void initState() {
    super.initState();
    final t = widget.editing;
    if (t != null) {
      _mode = t.hasHwpForm
          ? _FormMode.hwp
          : t.markdown != null
          ? _FormMode.markdown
          : _FormMode.basic;
      _nameController.text = t.name;
      _participantController.text = t.participants.join(', ');
      _placeController.text = t.place ?? '';
      _hostController.text = t.host ?? '';
      _recorderController.text = t.recorder ?? '';
      if (t.markdown != null) _markdownController.text = t.markdown!;
      if (t.hasHwpForm) {
        _hwpBytes = t.hwpForm;
        _hwpFileName = '${t.name}.hwp';
        _hwpFields = Map.of(t.hwpFields);
        for (final e in t.hwpDefaults.entries) {
          _hwpDefaultControllers[e.key] = TextEditingController(text: e.value);
        }
      }
    }
    // 입력하는 동안 칸 미리보기를 새로 그린다.
    _markdownController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _participantController.dispose();
    _nameController.dispose();
    _placeController.dispose();
    _hostController.dispose();
    _recorderController.dispose();
    for (final c in _hwpDefaultControllers.values) {
      c.dispose();
    }
    _markdownController.dispose();
    super.dispose();
  }

  List<String> get _participants => _participantController.text
      .split(',')
      .map((p) => p.trim().replaceAll(RegExp(r'\s+'), ' '))
      .where((p) => p.isNotEmpty)
      .toList();

  Future<void> _save() async {
    final participants = _participants;
    final markdown = _markdownController.text.trim();
    final sections = markdownSections(markdown);
    final name = _nameController.text.trim();
    final String? error;
    if (_mode == _FormMode.hwp) {
      error = _hwpBytes == null
          ? 'HWP 양식 파일을 올려 주세요.'
          : name.isEmpty
          ? '양식 이름을 입력해 주세요.'
          : _hwpFields.isEmpty
          ? 'HWP 양식 파일을 올려 주세요.'
          : null;
    } else if (_markdownMode) {
      error = name.isEmpty
          ? '양식 이름을 입력해 주세요.'
          : sections.isEmpty
          ? '## 제목을 한 개 이상 써 주세요. 각 제목이 회의록의 칸이 돼요.'
          : markdown.length > maxTemplateMarkdownLength
          ? '양식이 너무 길어요. $maxTemplateMarkdownLength자 이내로 줄여 주세요.'
          : null;
    } else {
      error = participants.isEmpty ? '참석자를 한 명 이상 입력해 주세요.' : null;
    }
    if (error != null) {
      setState(() => _formError = error);
      return;
    }

    setState(() {
      _formError = null;
      _isSaving = true;
    });
    try {
      final repo = ref.read(templateRepositoryProvider);
      final editing = widget.editing;
      Future<void> save({
        required String name,
        required List<String> agendaItems,
        String? markdown,
        Uint8List? hwpForm,
        Map<String, HwpFieldKind> hwpFields = const {},
        Map<String, String> hwpDefaults = const {},
      }) {
        final shortName = name.length > 100 ? name.substring(0, 100) : name;
        if (editing != null) {
          return repo.update(
            editing.id,
            name: shortName,
            agendaItems: agendaItems,
            participants: participants,
            markdown: markdown,
            hwpForm: hwpForm,
            hwpFields: hwpFields,
            hwpDefaults: hwpDefaults,
            place: _placeController.text,
            host: _hostController.text,
            recorder: _recorderController.text,
          );
        }
        return repo.create(
          name: shortName,
          agendaItems: agendaItems,
          participants: participants,
          markdown: markdown,
          hwpForm: hwpForm,
          hwpFields: hwpFields,
          hwpDefaults: hwpDefaults,
          place: _placeController.text,
          host: _hostController.text,
          recorder: _recorderController.text,
        );
      }

      if (_mode == _FormMode.hwp) {
        await save(
          name: name,
          agendaItems: const [],
          hwpForm: _hwpBytes,
          hwpFields: _hwpFields,
          hwpDefaults: {
            for (final e in _hwpFields.entries)
              if (e.value == HwpFieldKind.none)
                e.key: _hwpDefaultControllers[e.key]?.text ?? '',
          },
        );
      } else if (_markdownMode) {
        await save(name: name, agendaItems: sections, markdown: markdown);
      } else {
        await save(
          name: fixedTemplateName(participants),
          agendaItems: const [],
        );
      }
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

  /// 장소·진행자·기록자: 녹음으로 알 수 없어 템플릿에서 미리 정해 둔다(모든 양식).
  List<Widget> _roleFields() => [
    const SizedBox(height: 18),
    const AppModalLabel('회의록에 늘 들어갈 칸 (선택)'),
    const SizedBox(height: 4),
    Text(
      '녹음으로는 알 수 없는 칸이에요. 정해 두면 이 템플릿으로 만든 회의에 미리 채워지고, '
      'HWP로 받을 때 바꿀 수 있어요.',
      style: TextStyle(fontSize: 12.5, color: WorkspaceColors.muted),
    ),
    const SizedBox(height: 8),
    Row(
      children: [
        for (final (i, (label, controller, hint)) in [
          ('장소', _placeController, '예: 3층 회의실'),
          ('진행자', _hostController, '예: 홍길동'),
          ('기록자', _recorderController, '예: 김철수'),
        ].indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: TextField(
              key: ValueKey('template-role-$label'),
              controller: controller,
              style: const TextStyle(fontSize: 14),
              decoration: appModalField(
                hintText: hint,
              ).copyWith(labelText: label),
            ),
          ),
        ],
      ],
    ),
  ];

  List<Widget> _hwpForm() => [
    const AppModalLabel('한글 양식 파일'),
    const SizedBox(height: 8),
    Row(
      children: [
        OutlinedButton.icon(
          key: const ValueKey('hwp-pick'),
          onPressed: _isSaving || _hwpScanning || _hwpClassifying
              ? null
              : _pickHwp,
          icon: _hwpScanning
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.upload_file_outlined, size: 18),
          label: Text(_hwpBytes == null ? 'HWP 파일 선택' : '다른 파일 선택'),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            _hwpScanning
                ? '양식을 읽는 중… (처음엔 몇 초 걸려요)'
                : _hwpClassifying
                ? 'AI가 칸 이름을 읽고 채울 내용을 고르는 중…'
                : _hwpFileName ?? '.hwp 양식 (${maxHwpFormBytes ~/ 1024}KB 이하)',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: WorkspaceColors.muted),
          ),
        ),
      ],
    ),
    const SizedBox(height: 8),
    Text(
      'AI가 표의 칸 이름을 읽고 칸마다 채울 내용을 골라요. 향후 계획·건의 사항처럼 정해진 항목이 아닌 칸은 '
      'HWP로 받을 때 AI가 회의록에서 맞는 내용을 골라 써요. 칸 이름 오른쪽이나 아래 빈칸에 채우고, '
      '모양이 특이하면 채울 자리에 {{일시}}처럼 적어 두세요.',
      key: const ValueKey('hwp-form-help'),
      style: TextStyle(fontSize: 12.5, color: WorkspaceColors.muted),
    ),
    const SizedBox(height: 18),
    const AppModalLabel('양식 이름'),
    const SizedBox(height: 8),
    TextField(
      key: const ValueKey('hwp-template-name'),
      controller: _nameController,
      style: const TextStyle(fontSize: 14),
      decoration: appModalField(hintText: '예: 동아리 회의록'),
    ),
    ..._hwpCells(),
  ];

  /// 사람이 적는 칸의 입력칸: 참석자·장소·진행자·기록자는 템플릿 항목, 나머지는 칸마다 따로.
  TextEditingController _cellController(String label, HwpFieldKind kind) =>
      switch (kind) {
        HwpFieldKind.participants => _participantController,
        HwpFieldKind.place => _placeController,
        HwpFieldKind.host => _hostController,
        HwpFieldKind.recorder => _recorderController,
        _ => _hwpDefaultControllers.putIfAbsent(
          label,
          () => TextEditingController(),
        ),
      };

  /// 양식을 올리면 칸을 "내가 적을 칸"과 "AI·앱이 채울 칸"으로 나눠 보여 준다.
  /// 칸마다 오른쪽에서 종류를 바꾸면 그 칸이 다른 쪽으로 옮겨 간다.
  List<Widget> _hwpCells() {
    if (_hwpFields.isEmpty) return const [];
    final mine = [
      for (final e in _hwpFields.entries)
        if (userHwpFieldKinds.contains(e.value)) e.key,
    ];
    final auto = [
      for (final e in _hwpFields.entries)
        if (!userHwpFieldKinds.contains(e.value)) e.key,
    ];
    return [
      if (_hwpClassifying) ...[
        const SizedBox(height: 14),
        Text(
          'AI가 칸 이름을 읽고 나누는 중이에요. 끝나면 아래 칸이 다시 나뉘어요.',
          key: const ValueKey('hwp-classifying'),
          style: TextStyle(fontSize: 12.5, color: WorkspaceColors.muted),
        ),
      ],
      const SizedBox(height: 18),
      AppModalLabel('내가 적을 칸 (${mine.length})'),
      const SizedBox(height: 4),
      Text(
        mine.isEmpty
            ? '사람이 적어야 하는 칸이 없어요. 모든 칸을 앱과 AI가 채워요.'
            : '회의록으로는 알 수 없는 칸이에요. 지금 적어 두면 늘 들어가고, '
                  '비워 두면 HWP로 받을 때 적을 수 있어요.',
        style: TextStyle(fontSize: 12.5, color: WorkspaceColors.muted),
      ),
      const SizedBox(height: 8),
      for (final label in mine)
        _cellRow(
          label,
          TextField(
            key: ValueKey('hwp-cell-input-$label'),
            controller: _cellController(label, _hwpFields[label]!),
            enabled: !_isSaving,
            style: const TextStyle(fontSize: 14),
            decoration: appModalField(
              hintText: _hwpFields[label] == HwpFieldKind.participants
                  ? '쉼표로 구분 (예: 홍길동, 김철수)'
                  : '비워 두면 받을 때 적어요',
            ),
          ),
        ),
      const SizedBox(height: 18),
      AppModalLabel('AI·앱이 채울 칸 (${auto.length})'),
      const SizedBox(height: 4),
      Text(
        '녹음과 회의록으로 채우는 칸이에요. 정해진 항목이 아닌 칸은 HWP로 받을 때 '
        'AI가 칸 이름에 맞게 써서 보여 주고, 고칠 수 있어요.',
        style: TextStyle(fontSize: 12.5, color: WorkspaceColors.muted),
      ),
      const SizedBox(height: 8),
      for (final label in auto) _cellRow(label, null),
    ];
  }

  /// 칸 한 줄: 칸 이름, (사람이 적는 칸이면) 입력칸, 칸 종류 메뉴.
  Widget _cellRow(String label, Widget? input) => Padding(
    key: ValueKey('hwp-cell-$label'),
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        SizedBox(
          width: input == null ? null : 130,
          child: input == null
              ? null
              : Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
        Expanded(
          child:
              input ??
              Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 190,
          child: DropdownButtonFormField<HwpFieldKind>(
            // 종류가 바뀌면 다른 쪽으로 옮겨 가므로 종류도 키에 넣는다.
            key: ValueKey('hwp-field-$label-${_hwpFields[label]!.name}'),
            initialValue: _hwpFields[label],
            isDense: true,
            isExpanded: true,
            decoration: appModalField(),
            items: [
              for (final k in HwpFieldKind.values)
                DropdownMenuItem(
                  value: k,
                  child: Text(
                    k.label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
            ],
            onChanged: _isSaving
                ? null
                : (k) => setState(
                    () => _hwpFields = {
                      ..._hwpFields,
                      label: k ?? HwpFieldKind.none,
                    },
                  ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final sections = markdownSections(_markdownController.text);
    return AppModal(
      title: widget.editing == null ? '템플릿 추가' : '템플릿 수정',
      subtitle: switch (_mode) {
        _FormMode.markdown => '## 제목마다 회의록의 칸이 하나씩 생겨요.',
        _FormMode.hwp => '한글 양식을 올리면 회의록을 그 양식 그대로 HWP로 내려받을 수 있어요.',
        _FormMode.basic => '양식은 고정이며 참석자만 입력합니다.',
      },
      icon: Icons.dashboard_customize_outlined,
      width: _mode == _FormMode.basic ? 520 : 640,
      maxHeight: 760,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SegmentedButton<_FormMode>(
            segments: const [
              ButtonSegment(value: _FormMode.basic, label: Text('기본 양식')),
              ButtonSegment(value: _FormMode.markdown, label: Text('마크다운')),
              ButtonSegment(value: _FormMode.hwp, label: Text('한글(HWP) 양식')),
            ],
            selected: {_mode},
            showSelectedIcon: false,
            onSelectionChanged: _isSaving || _hwpScanning
                ? null
                : (v) => setState(() {
                    _mode = v.first;
                    _formError = null;
                  }),
          ),
          const SizedBox(height: 18),
          if (_mode == _FormMode.hwp)
            ..._hwpForm()
          else if (_markdownMode) ...[
            const AppModalLabel('양식 이름'),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('template-name'),
              controller: _nameController,
              autofocus: true,
              style: const TextStyle(fontSize: 14),
              decoration: appModalField(hintText: '예: 주간 회의'),
            ),
            const SizedBox(height: 18),
            const AppModalLabel('참석자 (선택)'),
            const SizedBox(height: 8),
            TextField(
              controller: _participantController,
              style: const TextStyle(fontSize: 14),
              decoration: appModalField(hintText: '쉼표로 구분 (예: 홍길동, 김철수)'),
            ),
            ..._roleFields(),
            const SizedBox(height: 18),
            const AppModalLabel('회의록 양식 (마크다운)'),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('template-markdown'),
              controller: _markdownController,
              minLines: 6,
              maxLines: 12,
              style: const TextStyle(fontSize: 14, height: 1.55),
              decoration: appModalField(hintText: '## 칸 제목'),
            ),
            const SizedBox(height: 14),
            Text(
              sections.isEmpty
                  ? '아직 칸이 없어요. "## 제목" 줄을 써 주세요.'
                  : '이 양식으로 만들어질 회의록 칸 (${sections.length}개)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: WorkspaceColors.muted,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, title) in sections.indexed)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: WorkspaceColors.primarySoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${i + 1}. $title',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: WorkspaceColors.primary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '## 제목만 칸이 되고, ### 이하 제목과 목록은 칸으로 만들어지지 않아요. '
              'AI가 각 칸에 요약, 주요 의견, 결론, 할 일을 채워요.',
              style: TextStyle(fontSize: 12.5, color: WorkspaceColors.muted),
            ),
          ] else ...[
            const AppModalLabel('참석자'),
            const SizedBox(height: 8),
            TextField(
              controller: _participantController,
              autofocus: true,
              style: const TextStyle(fontSize: 14),
              decoration: appModalField(hintText: '쉼표로 구분 (예: 홍길동, 김철수)'),
              onSubmitted: (_) => _isSaving ? null : _save(),
            ),
            ..._roleFields(),
            const SizedBox(height: 18),
            const AppModalLabel('회의록 양식 (고정)'),
            const SizedBox(height: 8),
            const MinutesLayoutPreview(),
          ],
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
          onPressed: _isSaving || _hwpClassifying ? null : _save,
        ),
      ],
    );
  }
}

/// 고정 양식(기본 회의록 양식) 미리보기. 편집할 수 없다.
