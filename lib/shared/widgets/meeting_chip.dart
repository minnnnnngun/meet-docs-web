import 'package:flutter/material.dart';

import '../../core/theme/workspace_theme.dart';

/// 회색 바탕의 작은 회의 이름 표시.
class MeetingChip extends StatelessWidget {
  const MeetingChip(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 200),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: WorkspaceColors.soft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12.5, color: WorkspaceColors.muted),
      ),
    );
  }
}
