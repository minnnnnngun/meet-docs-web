import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

import '../../../core/theme/workspace_theme.dart';
import '../../meeting/model/meeting_minutes_layout.dart';

/// 고정 회의록 양식(회의 안건 → 안건 1~3·결론 → 기타)을 실제 문서처럼 보여 준다.
/// 마크다운 기호(##, ---)를 그대로 노출하지 않는다.
class MinutesLayoutPreview extends StatelessWidget {
  const MinutesLayoutPreview({super.key});

  @override
  Widget build(BuildContext context) {
    const ink = TextStyle(color: WorkspaceColors.ink, height: 1.5);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      decoration: BoxDecoration(
        color: WorkspaceColors.soft,
        border: Border.all(color: WorkspaceColors.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: MarkdownBody(
        data: MeetingMinutesLayout(const []).toMarkdown().trim(),
        styleSheet: MarkdownStyleSheet(
          p: ink.copyWith(fontSize: 14),
          listBullet: ink.copyWith(fontSize: 14),
          h2: ink.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
          h2Padding: const EdgeInsets.only(top: 4),
          h3: const TextStyle(
            color: WorkspaceColors.primary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          blockSpacing: 8,
          horizontalRuleDecoration: const BoxDecoration(
            border: Border(top: BorderSide(color: WorkspaceColors.line)),
          ),
        ),
      ),
    );
  }
}
