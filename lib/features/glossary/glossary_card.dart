import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/error_message.dart';
import '../../core/theme/workspace_theme.dart';
import 'glossary_repository.dart';

/// 자주 쓰는 용어를 등록·삭제한다. 받아쓰기와 정리 때 표기 힌트로 쓰인다.
class GlossaryCard extends ConsumerStatefulWidget {
  const GlossaryCard({super.key});

  @override
  ConsumerState<GlossaryCard> createState() => _GlossaryCardState();
}

class _GlossaryCardState extends ConsumerState<GlossaryCard> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _save(List<String> terms) async {
    try {
      await ref.read(glossaryRepositoryProvider).save(terms);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('용어 저장 실패: ${friendlyError(e)}')),
        );
      }
    }
  }

  Future<void> _add(List<String> current) async {
    final added = _input.text.split(RegExp('[,\\n]'));
    _input.clear();
    await _save([...current, ...added]);
  }

  @override
  Widget build(BuildContext context) {
    final terms = ref.watch(glossaryProvider).valueOrNull ?? const <String>[];
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.spellcheck,
                  size: 20,
                  color: WorkspaceColors.primary,
                ),
                const SizedBox(width: 8),
                Text('자주 쓰는 용어', style: textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '사람·프로젝트 이름처럼 자주 나오는 말을 적어 두면 받아쓰기와 정리 때 이 표기를 씁니다.',
              style: textTheme.bodySmall?.copyWith(
                color: WorkspaceColors.muted,
              ),
            ),
            const SizedBox(height: 14),
            if (terms.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in terms)
                    InputChip(
                      label: Text(t),
                      deleteButtonTooltipMessage: '$t 지우기',
                      onDeleted: () => _save([...terms.where((x) => x != t)]),
                    ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            TextField(
              controller: _input,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _add(terms),
              decoration: InputDecoration(
                hintText: '예: MeetDocs, 홍길동 (쉼표로 여러 개)',
                suffixIcon: IconButton(
                  tooltip: '추가',
                  icon: const Icon(Icons.add),
                  onPressed: () => _add(terms),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
