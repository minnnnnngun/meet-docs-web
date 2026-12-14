part of 'detail_screen.dart';

class _ActionChecklist extends ConsumerWidget {
  final AgendaItem item;
  final String meetingId;
  const _ActionChecklist({
    super.key,
    required this.item,
    required this.meetingId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = item.actionItems;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '할 일',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: WorkspaceColors.muted,
            ),
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < actions.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: Checkbox(
                      value: item.isActionChecked(i),
                      onChanged: (v) => setActionChecked(
                        context,
                        ref,
                        meetingId,
                        item.id,
                        i,
                        actions[i],
                        v ?? false,
                      ),
                      activeColor: WorkspaceColors.primaryDeep,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      actions[i],
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: item.isActionChecked(i)
                            ? WorkspaceColors.muted
                            : WorkspaceColors.ink,
                        decoration: item.isActionChecked(i)
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => deleteActionItem(
                      context,
                      ref,
                      meetingId,
                      item.id,
                      i,
                      actions[i],
                    ),
                    icon: const Icon(Icons.close, size: 18),
                    color: WorkspaceColors.muted,
                    tooltip: '할 일 삭제',
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
