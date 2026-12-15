import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme/workspace_theme.dart';
import 'motion.dart';

/// 동그라미 안에서 위 화살표가 아래에서 올라와 위로 빠져나가기를 반복한다.
/// 두 개가 반 박자씩 엇갈려 끊김 없이 이어진다. 바깥에는 물결 고리가 퍼진다.
/// [active]가 꺼져 있거나 "동작 줄이기"면 화살표 하나가 가운데에 멈춰 있다.
class RisingArrows extends StatefulWidget {
  const RisingArrows({
    super.key,
    required this.size,
    this.active = true,
    this.rings = false,
  });

  final double size;
  final bool active;

  /// 바깥으로 퍼지는 물결 고리(큰 진행 화면용).
  final bool rings;

  @override
  State<RisingArrows> createState() => _RisingArrowsState();
}

class _RisingArrowsState extends State<RisingArrows>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  bool get _moving => widget.active && !reduceMotion(context);

  void _sync() {
    if (_moving) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c
        ..stop()
        ..value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(RisingArrows old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final color = WorkspaceColors.primary;
    return SizedBox.square(
      dimension: s,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final moving = _moving;
          Widget arrow(int i) {
            // i번째 화살표의 진행(0 → 1: 아래에서 위로).
            final p = moving ? (t + i * 0.5) % 1.0 : 0.5;
            final y = (0.5 - p) * s * 0.55;
            final fade = moving ? sin(p * pi).clamp(0.0, 1.0) : 1.0;
            return Opacity(
              opacity: i == 1 && !moving ? 0 : fade,
              child: Transform.translate(
                key: ValueKey('arrow-$i'),
                offset: Offset(0, y),
                child: Icon(
                  Icons.arrow_upward_rounded,
                  size: s * (widget.rings ? 0.36 : 0.46),
                  color: color,
                ),
              ),
            );
          }

          return Stack(
            alignment: Alignment.center,
            children: [
              if (widget.rings && moving)
                for (var i = 0; i < 2; i++)
                  _Ring(progress: (t + i * 0.5) % 1.0, size: s, color: color),
              Container(
                width: s * (widget.rings ? 0.72 : 1),
                height: s * (widget.rings ? 0.72 : 1),
                decoration: BoxDecoration(
                  color: WorkspaceColors.primarySoft,
                  shape: BoxShape.circle,
                ),
              ),
              ClipOval(
                child: SizedBox.square(
                  dimension: s * (widget.rings ? 0.72 : 1),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [arrow(0), arrow(1)],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({
    required this.progress,
    required this.size,
    required this.color,
  });

  final double progress;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final d = size * (0.72 + 0.28 * progress);
    return Container(
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: color.withValues(alpha: 0.35 * (1 - progress)),
          width: 2,
        ),
      ),
    );
  }
}
