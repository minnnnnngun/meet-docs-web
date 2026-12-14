import 'package:flutter/material.dart';

import '../../../core/theme/workspace_theme.dart';
import '../../../shared/widgets/motion.dart';

/// 앱 화면 그림을 두 줄로 세워 서로 반대 방향으로 천천히 흘려 보낸다.
/// 그림을 두 벌 이어 붙여, 끝에 닿으면 끊김 없이 처음으로 이어진다.
class RollingShowcase extends StatefulWidget {
  const RollingShowcase({
    super.key,
    required this.images,
    this.period = const Duration(seconds: 48),
  });

  /// 에셋 경로. 짝수 번째는 왼쪽 줄, 홀수 번째는 오른쪽 줄.
  final List<String> images;
  final Duration period;

  @override
  State<RollingShowcase> createState() => _RollingShowcaseState();
}

class _RollingShowcaseState extends State<RollingShowcase>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.period,
    value: 0.25,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final columns = [
      [for (var i = 0; i < widget.images.length; i += 2) widget.images[i]],
      [for (var i = 1; i < widget.images.length; i += 2) widget.images[i]],
    ];
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 20.0;
        final colW = (box.maxWidth - gap) / 2;
        final cardH = colW / 1.5 + gap;
        return ClipRect(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < 2; i++) ...[
                  if (i == 1) const SizedBox(width: gap),
                  SizedBox(
                    width: colW,
                    height: box.maxHeight,
                    child: OverflowBox(
                      alignment: Alignment.topCenter,
                      maxHeight: double.infinity,
                      child: Transform.translate(
                        key: ValueKey('roll-$i'),
                        offset: Offset(
                          0,
                          -(i == 0 ? _c.value : 1 - _c.value) *
                              cardH *
                              columns[i].length,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final path in [...columns[i], ...columns[i]])
                              Padding(
                                padding: const EdgeInsets.only(bottom: gap),
                                child: _Shot(path: path, width: colW),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Shot extends StatelessWidget {
  const _Shot({required this.path, required this.width});

  final String path;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: width / 1.5,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: WorkspaceColors.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Image.asset(
          path,
          fit: BoxFit.cover,
          alignment: Alignment.topLeft,
          gaplessPlayback: true,
          errorBuilder: (context, error, stack) =>
              ColoredBox(color: WorkspaceColors.soft),
        ),
      ),
    );
  }
}
