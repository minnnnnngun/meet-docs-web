// v5 (2026-12-16): 곧 없어질 axisAlignment 대신 alignment를 쓴다(같은 모양).
import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/workspace_theme.dart';
import 'motion.dart';

/// 할 일 글자. [struck]가 켜지면 글자가 흐려지고 취소선이 왼쪽부터 그어진다.
/// 여러 줄이면 첫 줄부터 차례로 긋는다.
class StrikeText extends StatelessWidget {
  const StrikeText(
    this.text, {
    super.key,
    required this.struck,
    this.style,
    this.maxLines,
  });

  final String text;
  final bool struck;
  final TextStyle? style;

  /// 정하면 그 줄 수에서 "…"로 자르고, 취소선도 보이는 글자까지만 긋는다.
  final int? maxLines;

  Widget _at(BuildContext context, double t) {
    // Text 위젯처럼 화면 기본 글꼴 설정과 합쳐야 줄 위치·길이가 글자와 맞는다.
    final base = DefaultTextStyle.of(context).style.merge(style);
    final muted = WorkspaceColors.muted;
    final textStyle = base.copyWith(
      color: Color.lerp(base.color ?? WorkspaceColors.ink, muted, t),
    );
    return CustomPaint(
      foregroundPainter: StrikePainter(
        text: text,
        style: textStyle,
        color: muted,
        progress: t,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: maxLines,
      ),
      child: Text(
        text,
        style: textStyle,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final end = struck ? 1.0 : 0.0;
    if (reduceMotion(context)) return _at(context, end);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: end),
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeInOutCubic,
      builder: (context, t, _) => _at(context, t),
    );
  }
}

/// 글자 줄마다 가운데 높이에 선을 긋는다. [progress]는 전체 길이 중 그은 비율.
class StrikePainter extends CustomPainter {
  StrikePainter({
    required this.text,
    required this.style,
    required this.color,
    required this.progress,
    required this.textDirection,
    this.textScaler = TextScaler.noScaling,
    this.maxLines,
  });

  final String text;
  final TextStyle style;
  final Color color;
  final double progress;
  final TextDirection textDirection;
  final TextScaler textScaler;
  final int? maxLines;

  List<LineMetrics> _lines(Size size) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: textDirection,
      textScaler: textScaler,
      maxLines: maxLines,
      ellipsis: maxLines == null ? null : '\u2026',
    )..layout(maxWidth: size.width);
    final lines = tp.computeLineMetrics();
    tp.dispose();
    return lines;
  }

  /// 지금 그은 선의 총 길이(테스트용).
  double lineLength(Size size) {
    final total = _lines(size).fold<double>(0, (n, l) => n + l.width);
    return total * progress.clamp(0, 1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final lines = _lines(size);
    var remaining = lineLength(size);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (final l in lines) {
      if (remaining <= 0) break;
      final len = remaining < l.width ? remaining : l.width;
      final y = l.baseline - l.ascent * 0.32;
      canvas.drawLine(Offset(l.left, y), Offset(l.left + len, y), paint);
      remaining -= len;
    }
  }

  @override
  bool shouldRepaint(StrikePainter old) =>
      old.progress != progress ||
      old.text != text ||
      old.color != color ||
      old.style != style ||
      old.maxLines != maxLines;
}

/// 체크하면: 체크 표시와 취소선을 먼저 보여 주고, 줄이 다 그어지면
/// 줄이 접히며 사라진 뒤에 [onCommit]으로 저장한다(목록에서 자리를 옮기는 할 일용).
/// 저장 뒤에도 화면에 남아 있으면 원래 모습으로 돌아온다.
class CheckAndLeave extends StatefulWidget {
  const CheckAndLeave({
    super.key,
    required this.checked,
    required this.onCommit,
    required this.builder,
  });

  final bool checked;
  final Future<void> Function(bool checked) onCommit;
  final Widget Function(
    BuildContext context,
    bool shownChecked,
    ValueChanged<bool?> onChanged,
  )
  builder;

  @override
  State<CheckAndLeave> createState() => _CheckAndLeaveState();
}

class _CheckAndLeaveState extends State<CheckAndLeave>
    with SingleTickerProviderStateMixin {
  static const _strike = Duration(milliseconds: 380);
  late final AnimationController _leave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  late final Animation<double> _size = CurvedAnimation(
    parent: _leave,
    curve: Curves.easeInCubic,
  );
  bool? _shown;
  bool _busy = false;

  /// 저장했지만 목록에 아직 반영되지 않은 값. 반영될 때까지 접힌 채로 둔다.
  bool? _pending;
  Timer? _giveUp;

  /// 저장이 끝내 반영되지 않으면(실패 등) 이만큼 기다린 뒤 원래대로 돌린다.
  static const _waitForList = Duration(seconds: 4);

  Future<void> _onChanged(bool? v) async {
    if (v == null || _busy) return;
    if (reduceMotion(context)) {
      await widget.onCommit(v);
      return;
    }
    _busy = true;
    setState(() => _shown = v);
    await Future<void>.delayed(_strike);
    if (mounted) await _leave.reverse();
    _pending = v;
    await widget.onCommit(v);
    if (!mounted) return;
    if (widget.checked == v) {
      _restore();
    } else {
      _giveUp = Timer(_waitForList, _restore);
    }
  }

  /// 접었던 줄을 다시 펼친다(목록에 남아 있을 때만 보인다).
  void _restore() {
    _giveUp?.cancel();
    _giveUp = null;
    if (!mounted) return;
    setState(() {
      _shown = null;
      _pending = null;
      _busy = false;
    });
    if (reduceMotion(context)) {
      _leave.value = 1;
    } else {
      _leave.forward();
    }
  }

  @override
  void didUpdateWidget(CheckAndLeave old) {
    super.didUpdateWidget(old);
    if (_pending != null && widget.checked == _pending) _restore();
  }

  @override
  void dispose() {
    _giveUp?.cancel();
    _leave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.builder(context, _shown ?? widget.checked, _onChanged);
    return SizeTransition(
      sizeFactor: _size,
      alignment: AlignmentDirectional.topStart, // 예전 axisAlignment: -1과 같다.
      child: FadeTransition(opacity: _size, child: child),
    );
  }
}

/// 체크될 때 체크 상자가 살짝 커졌다가 돌아온다(해제할 땐 그대로).
class CheckPop extends StatefulWidget {
  const CheckPop({super.key, required this.checked, required this.child});

  final bool checked;
  final Widget child;

  @override
  State<CheckPop> createState() => _CheckPopState();
}

class _CheckPopState extends State<CheckPop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final Animation<double> _scale = TweenSequence([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.22,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.22,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.elasticOut)),
      weight: 60,
    ),
  ]).animate(_c);

  @override
  void didUpdateWidget(CheckPop old) {
    super.didUpdateWidget(old);
    if (widget.checked && !old.checked && !reduceMotion(context)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _scale, child: widget.child);
}
