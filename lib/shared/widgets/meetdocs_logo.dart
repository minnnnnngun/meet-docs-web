import 'package:flutter/material.dart';

import '../../core/theme/workspace_theme.dart';

/// 검은 둥근 사각형 안의 음파 막대. [inverted]면 밝은 바탕에 어두운 막대.
class MeetDocsMark extends StatelessWidget {
  const MeetDocsMark({super.key, this.size = 30, this.inverted = false});

  final double size;
  final bool inverted;

  static const _bars = [0.38, 0.7, 1.0, 0.55, 0.32];

  @override
  Widget build(BuildContext context) {
    final bg = inverted ? WorkspaceColors.onStrong : WorkspaceColors.strong;
    final fg = inverted ? WorkspaceColors.strong : WorkspaceColors.onStrong;
    final barWidth = size * 0.075;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, h) in _bars.indexed) ...[
            if (i > 0) SizedBox(width: barWidth * 0.9),
            Container(
              width: barWidth,
              height: size * 0.48 * h,
              decoration: BoxDecoration(
                color: fg,
                borderRadius: BorderRadius.circular(barWidth),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 마크 + "meetdocs" 글자.
class MeetDocsLogo extends StatelessWidget {
  const MeetDocsLogo({super.key, this.size = 30, this.fontSize = 21});

  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'MeetDocs',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MeetDocsMark(size: size),
            SizedBox(width: size * 0.32),
            Flexible(
              child: Text(
                'meetdocs',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: WorkspaceColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
