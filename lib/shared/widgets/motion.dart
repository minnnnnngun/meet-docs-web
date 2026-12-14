import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/theme/workspace_theme.dart';

/// 운영체제의 "동작 줄이기" 설정을 따른다.
bool reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// 나타날 때 살짝 위로 올라오며 서서히 보인다.
/// [index]마다 40ms씩 늦게 시작해 목록이 차례로 나타난다(최대 8번째까지).
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  static const _step = 40;
  static const _run = 260;
  late final int _delay = min(widget.index, 8) * _step;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _delay + _run),
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Interval(_delay / (_delay + _run), 1, curve: Curves.easeOutCubic),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return widget.child;
    return FadeTransition(
      opacity: _t,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.06),
          end: Offset.zero,
        ).animate(_t),
        child: widget.child,
      ),
    );
  }
}

/// 숫자가 0(또는 이전 값)에서 [value]까지 올라간다.
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, this.style});

  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return Text('$value', style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('${v.round()}', style: style),
    );
  }
}

/// 불러오는 동안 보여 줄 회색 상자. [Shimmer] 안에 두면 함께 반짝인다.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 6,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: WorkspaceColors.soft,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// 안의 회색 상자들 위로 밝은 띠가 지나가게 한다.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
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
    final child = Semantics(
      label: '불러오는 중',
      liveRegion: true,
      child: ExcludeSemantics(child: widget.child),
    );
    if (reduceMotion(context)) return child;
    final base = WorkspaceColors.soft;
    final glow = WorkspaceColors.dark
        ? const Color(0xFF2E2E34)
        : const Color(0xFFFCFCFD);
    return AnimatedBuilder(
      animation: _c,
      child: child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (rect) {
          final x = -1.5 + 3 * _c.value;
          return LinearGradient(
            begin: Alignment(x - 1, 0),
            end: Alignment(x + 1, 0),
            colors: [base, glow, base],
            stops: const [0.35, 0.5, 0.65],
          ).createShader(rect);
        },
        child: child,
      ),
    );
  }
}

/// 목록 자리 표시: 줄마다 왼쪽 네모, 두 줄 글자, 오른쪽 짧은 막대.
class SkeletonRows extends StatelessWidget {
  const SkeletonRows({
    super.key,
    this.count = 3,
    this.leading = 22,
    this.trailing = true,
  });

  final int count;

  /// 왼쪽 네모 크기. 0이면 없음.
  final double leading;
  final bool trailing;

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: Column(
        children: [
          for (var i = 0; i < count; i++)
            Container(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: WorkspaceColors.line)),
              ),
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Row(
                children: [
                  if (leading > 0) ...[
                    SkeletonBox(
                      width: leading,
                      height: leading,
                      radius: leading > 30 ? 10 : 5,
                    ),
                    const SizedBox(width: 16),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FractionallySizedBox(
                          widthFactor: [0.55, 0.4, 0.48][i % 3],
                          child: const SkeletonBox(height: 15),
                        ),
                        const SizedBox(height: 8),
                        FractionallySizedBox(
                          widthFactor: [0.32, 0.26, 0.38][i % 3],
                          child: const SkeletonBox(height: 11),
                        ),
                      ],
                    ),
                  ),
                  if (trailing) ...[
                    const SizedBox(width: 16),
                    const SkeletonBox(width: 88, height: 24, radius: 12),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 숫자 칸 자리 표시(이름 + 큰 숫자).
class SkeletonNumber extends StatelessWidget {
  const SkeletonNumber({super.key});

  @override
  Widget build(BuildContext context) {
    return const Shimmer(
      child: Padding(
        padding: EdgeInsets.only(top: 6),
        child: SkeletonBox(width: 44, height: 36, radius: 8),
      ),
    );
  }
}

/// 회의록 상세 자리 표시: 제목, 날짜, 버튼 줄, 카드 두 장.
class DetailSkeleton extends StatelessWidget {
  const DetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget card(double h) => Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: WorkspaceColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SkeletonBox(width: 120, height: 16),
          const SizedBox(height: 16),
          for (final f in [0.9, 0.75, 0.6])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FractionallySizedBox(
                widthFactor: f,
                child: const SkeletonBox(height: 12),
              ),
            ),
          SizedBox(height: h),
        ],
      ),
    );
    // 화면이 낮으면 아래를 잘라낸다(스크롤은 막음).
    return Shimmer(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 940),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(36, 48, 36, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SkeletonBox(width: 280, height: 28),
                  const SizedBox(height: 12),
                  const SkeletonBox(width: 140, height: 13),
                  const SizedBox(height: 20),
                  const Row(
                    children: [
                      SkeletonBox(width: 96, height: 40, radius: 20),
                      SizedBox(width: 10),
                      SkeletonBox(width: 120, height: 40, radius: 20),
                      SizedBox(width: 10),
                      SkeletonBox(width: 96, height: 40, radius: 20),
                    ],
                  ),
                  const SizedBox(height: 28),
                  card(0),
                  card(40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
