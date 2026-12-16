// v7 (2026-12-16): 완료 화면에 '양식 바꾸기'(다시 정리) 버튼.
// v5 (2026-12-16): 정리된 안건 미리보기를 받아쓰는 중(긴 회의의 앞부분)에도 보여 주고, 이 탭에서
//   처리하지 않아도 회의 문서에 남은 미리보기(previewItems)로 보여 준다.
// v3 (2026-12-16): AI 정리 중에 Claude가 다 쓴 안건부터 카드로 보여 준다(_AnalysisPreview).
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/widgets/motion.dart';
import '../../../core/network/error_message.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../core/utils/clock_provider.dart';
import '../../../shared/widgets/rising_arrows.dart';
import '../../../shared/widgets/sidebar.dart';
import '../../processing/ai/partial_agenda.dart';
import '../../processing/processing_provider.dart';
import '../export/minutes_download.dart';
import '../model/meeting_model.dart';
import '../provider/meeting_provider.dart';
import 'fixed_meeting_minutes.dart';
import 'template_change_button.dart';

/// 변환 진행 상황과 결과. 상태는 Firestore 회의 문서를 그대로 따른다.
class ResultScreen extends ConsumerWidget {
  final String meetingId;
  const ResultScreen({super.key, required this.meetingId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meetingAsync = ref.watch(meetingDetailProvider(meetingId));
    final runningHere = ref.watch(processingProvider).contains(meetingId);
    final now = nowFrom(ref);

    return WorkspaceScaffold(
      title: '회의록 변환',
      body: SingleChildScrollView(
        child: WorkspacePage(
          maxWidth: 880,
          child: meetingAsync.when(
            data: (meeting) {
              final hasRawText = meeting.rawText?.trim().isNotEmpty == true;
              void retryAnalyze() => ref
                  .read(processingProvider.notifier)
                  .reanalyze(
                    meeting.id,
                    meeting.rawText!,
                    meeting.sectionTitles,
                    participants: meeting.participantList,
                  );
              final cached =
                  ref.watch(hasCachedAudioProvider(meeting.id)).valueOrNull ==
                  true;
              void retryAudio() => ref
                  .read(processingProvider.notifier)
                  .retryWithCachedAudio(meeting);
              if (!runningHere && meeting.isStalled(now)) {
                return _ErrorCard(
                  title: '처리가 중단되었습니다',
                  message: cached
                      ? '처리가 중단되었습니다. 이 브라우저에 남아 있는 음성으로 다시 처리할 수 있습니다.'
                      : hasRawText
                      ? '처리가 중단되었습니다. 받아쓴 원문으로 다시 정리할 수 있습니다.'
                      : '처리가 중단되었습니다. 음성 파일을 다시 올려 주세요.',
                  retryAnalyze: hasRawText ? retryAnalyze : null,
                  retryAudio: cached ? retryAudio : null,
                );
              }
              return switch (meeting.status) {
                MeetingStatus.transcribing ||
                MeetingStatus.analyzing => _Processing(
                  meeting: meeting,
                  preview: ref.watch(
                    analysisPreviewProvider.select((m) => m[meeting.id]),
                  ),
                ),
                MeetingStatus.failed => _ErrorCard(
                  title: '처리 중 오류가 발생했어요',
                  message: meeting.error ?? '처리 중 오류가 발생했습니다.',
                  retryAnalyze: hasRawText ? retryAnalyze : null,
                  retryAudio: cached ? retryAudio : null,
                ),
                MeetingStatus.completed => _Result(meeting: meeting),
              };
            },
            loading: () => const DetailSkeleton(),
            error: (e, _) => Text('오류: ${friendlyError(e)}'),
          ),
        ),
      ),
    );
  }
}

class _Processing extends StatelessWidget {
  const _Processing({required this.meeting, this.preview});

  final Meeting meeting;

  /// Claude가 지금까지 쓴 정리 결과(없으면 null).
  final String? preview;

  /// 보여 줄 미리보기. 이 탭의 정리 글이 없으면 회의 문서에 남은 것을 쓴다.
  PartialAgenda? _partial() {
    final text = preview;
    final PartialAgenda p = text != null && text.isNotEmpty
        ? readPartialAgenda(text)
        : (finished: meeting.previewItems, drafting: meeting.previewDrafting);
    return p.finished.isEmpty && p.drafting == null ? null : p;
  }

  @override
  Widget build(BuildContext context) {
    final progress = meeting.progress;
    final transcribing = meeting.status == MeetingStatus.transcribing;
    final transcribeLabel = progress == null || progress.total <= 1
        ? '음성 변환 중'
        : '음성 변환 중 (${progress.done}/${progress.total})';
    // 받아쓰기가 전체의 약 80%. AI 정리는 얼마나 걸릴지 몰라 흐르는 막대.
    final double? barValue = transcribing
        ? (progress == null || progress.total <= 0
              ? 0.05
              : (progress.done / progress.total) * 0.8)
        : null;

    // 페이지 위아래 여백(약 76)을 뺀 화면 높이 안에서 세로 가운데.
    final minHeight = (MediaQuery.sizeOf(context).height - 96).clamp(
      0.0,
      double.infinity,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              transitionBuilder: (child, a) => ScaleTransition(
                scale: Tween(begin: 0.85, end: 1.0).animate(a),
                child: FadeTransition(opacity: a, child: child),
              ),
              child: transcribing
                  ? const RisingArrows(
                      key: ValueKey('arrows'),
                      size: 180,
                      rings: true,
                    )
                  : const _AiSparkle(key: ValueKey('ai-sparkle'), size: 180),
            ),
            const SizedBox(height: 28),
            Text(
              transcribing ? '회의록을 만들고 있어요' : 'AI가 회의록을 정리하고 있어요',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: WorkspaceColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              transcribing
                  ? '음성을 글로 옮기는 중이에요. 길이에 따라 몇 분 걸릴 수 있어요.'
                  : '안건, 결론, 할 일을 뽑아내는 중이에요. 거의 다 됐어요.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: WorkspaceColors.muted),
            ),
            const SizedBox(height: 32),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: barValue ?? 1),
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.easeOutCubic,
                      builder: (context, v, _) => LinearProgressIndicator(
                        value: barValue == null ? null : v,
                        minHeight: 8,
                        backgroundColor: WorkspaceColors.soft,
                        color: WorkspaceColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _StepChip(
                          number: 1,
                          label: transcribeLabel,
                          state: transcribing ? _Step.now : _Step.done,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StepChip(
                          number: 2,
                          label: 'AI 정리 중',
                          state: transcribing ? _Step.later : _Step.now,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_partial() case final partial?)
              _AnalysisPreview(partial: partial),
            const SizedBox(height: 28),
            Text(
              '처리가 끝날 때까지 이 탭을 닫지 마세요. 다른 메뉴로 이동하는 것은 괜찮습니다.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: WorkspaceColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Step { done, now, later }

class _StepChip extends StatelessWidget {
  const _StepChip({
    required this.number,
    required this.label,
    required this.state,
  });

  final int number;
  final String label;
  final _Step state;

  @override
  Widget build(BuildContext context) {
    final now = state == _Step.now;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: now ? WorkspaceColors.primarySoft : WorkspaceColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: now ? WorkspaceColors.primary : WorkspaceColors.line,
        ),
      ),
      child: Row(
        children: [
          if (state == _Step.done)
            Icon(
              Icons.check_circle_rounded,
              size: 20,
              color: WorkspaceColors.primary,
            )
          else
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: now ? WorkspaceColors.primary : Colors.transparent,
                border: Border.all(
                  color: now ? WorkspaceColors.primary : WorkspaceColors.muted,
                ),
              ),
              child: Text(
                '$number',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: now ? WorkspaceColors.canvas : WorkspaceColors.muted,
                ),
              ),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: now ? FontWeight.w700 : FontWeight.w500,
                color: state == _Step.later
                    ? WorkspaceColors.muted
                    : WorkspaceColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// AI 정리 단계: 반짝이 아이콘이 천천히 숨 쉬듯 커졌다 작아지고 빛 고리가 돈다.
class _AiSparkle extends StatefulWidget {
  const _AiSparkle({super.key, required this.size});

  final double size;

  @override
  State<_AiSparkle> createState() => _AiSparkleState();
}

class _AiSparkleState extends State<_AiSparkle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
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
    final s = widget.size;
    final color = WorkspaceColors.primary;
    return SizedBox.square(
      dimension: s,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final breathe = 1 + 0.08 * sin(t * 2 * pi);
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.rotate(
                angle: t * 2 * pi,
                child: Container(
                  width: s * 0.9,
                  height: s * 0.9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(
                      colors: [
                        color.withValues(alpha: 0),
                        color.withValues(alpha: 0.45),
                        color.withValues(alpha: 0),
                      ],
                      stops: const [0.55, 0.8, 1],
                    ),
                  ),
                ),
              ),
              Container(
                width: s * 0.72,
                height: s * 0.72,
                decoration: BoxDecoration(
                  color: WorkspaceColors.primarySoft,
                  shape: BoxShape.circle,
                ),
              ),
              Transform.scale(
                scale: breathe,
                child: Icon(
                  Icons.auto_awesome_rounded,
                  size: s * 0.3,
                  color: color,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({
    required this.title,
    required this.message,
    this.retryAnalyze,
    this.retryAudio,
  });

  final String title;
  final String message;
  final VoidCallback? retryAnalyze;

  /// 이 브라우저에 보관된 음성으로 다시 처리(파일을 다시 올리지 않음).
  final VoidCallback? retryAudio;

  @override
  Widget build(BuildContext context) {
    final minHeight = (MediaQuery.sizeOf(context).height - 96).clamp(
      0.0,
      double.infinity,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _FailedMark(size: 180),
            const SizedBox(height: 28),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: WorkspaceColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: WorkspaceColors.muted),
              ),
            ),
            const SizedBox(height: 28),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (retryAudio != null)
                  FilledButton.icon(
                    onPressed: retryAudio,
                    icon: const Icon(Icons.replay),
                    label: const Text('음성으로 다시 처리'),
                  ),
                if (retryAnalyze != null)
                  OutlinedButton(
                    onPressed: retryAnalyze,
                    child: const Text('원문으로 다시 정리'),
                  ),
                if (retryAudio == null)
                  FilledButton(
                    onPressed: () => context.go('/'),
                    child: const Text('다른 파일 선택'),
                  )
                else
                  OutlinedButton(
                    onPressed: () => context.go('/'),
                    child: const Text('다른 파일 선택'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 실패 표시: 빨간 동그라미가 커지며 나타나고, X가 한 획씩 그어진 뒤
/// 좌우로 살짝 흔들린다. 한 번만 움직이고 멈춘다.
class _FailedMark extends StatefulWidget {
  const _FailedMark({required this.size});

  final double size;

  @override
  State<_FailedMark> createState() => _FailedMarkState();
}

class _FailedMarkState extends State<_FailedMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.value = 1;
    } else if (_c.value == 0 && !_c.isAnimating) {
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
    final s = widget.size;
    final color = WorkspaceColors.danger;
    return SizedBox.square(
      dimension: s,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          // 0~0.3: 동그라미, 0.25~0.75: X 두 획, 0.75~1: 흔들림
          final pop = Curves.easeOutBack.transform((t / 0.3).clamp(0.0, 1.0));
          final draw = ((t - 0.25) / 0.5).clamp(0.0, 1.0);
          final shakeT = ((t - 0.75) / 0.25).clamp(0.0, 1.0);
          final shake = sin(shakeT * pi * 4) * (1 - shakeT) * s * 0.04;
          return Stack(
            alignment: Alignment.center,
            children: [
              Opacity(
                opacity: (1 - t).clamp(0.0, 1.0) * 0.5,
                child: Container(
                  width: s * (0.72 + 0.28 * t),
                  height: s * (0.72 + 0.28 * t),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: color, width: 2),
                  ),
                ),
              ),
              Transform.translate(
                offset: Offset(shake, 0),
                child: Transform.scale(
                  scale: pop,
                  child: Container(
                    width: s * 0.72,
                    height: s * 0.72,
                    decoration: BoxDecoration(
                      color: WorkspaceColors.dangerSoft,
                      shape: BoxShape.circle,
                    ),
                    child: CustomPaint(
                      key: const ValueKey('error-x'),
                      painter: _XPainter(progress: draw, color: color),
                    ),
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

class _XPainter extends CustomPainter {
  _XPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.width * 0.075
      ..strokeCap = StrokeCap.round;
    final a = size.width * 0.34;
    final b = size.width * 0.66;
    final first = (progress * 2).clamp(0.0, 1.0);
    final second = (progress * 2 - 1).clamp(0.0, 1.0);
    if (first > 0) {
      canvas.drawLine(
        Offset(a, a),
        Offset.lerp(Offset(a, a), Offset(b, b), first)!,
        paint,
      );
    }
    if (second > 0) {
      canvas.drawLine(
        Offset(b, a),
        Offset.lerp(Offset(b, a), Offset(a, b), second)!,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_XPainter old) =>
      old.progress != progress || old.color != color;
}

class _Result extends StatelessWidget {
  const _Result({required this.meeting});

  final Meeting meeting;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              Icons.check_circle,
              color: WorkspaceColors.primaryDeep,
              size: 26,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text('회의록 생성 완료', style: textTheme.headlineMedium)),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${meeting.title} · ${meeting.formattedDate}',
          style: TextStyle(color: WorkspaceColors.muted),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => context.go('/detail/${meeting.id}'),
              icon: const Icon(Icons.article_outlined),
              label: const Text('회의록 보기'),
            ),
            MinutesDownloadButtons(meeting: meeting),
            TemplateChangeButton(meeting: meeting),
            TextButton(
              onPressed: () => context.go('/'),
              child: const Text('홈으로'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        FixedMeetingMinutes(
          items: meeting.agendaItems,
          sectionTitles: meeting.sectionTitles,
        ),
      ],
    );
  }
}

/// Claude가 쓰는 대로 다 만든 안건부터 보여 준다.
class _AnalysisPreview extends StatelessWidget {
  const _AnalysisPreview({required this.partial});

  final PartialAgenda partial;

  @override
  Widget build(BuildContext context) {
    final items = partial.finished;
    final drafting = partial.drafting;
    if (items.isEmpty && drafting == null) return const SizedBox.shrink();
    return ConstrainedBox(
      key: const ValueKey('analysis-preview'),
      constraints: const BoxConstraints(maxWidth: 640),
      child: Padding(
        padding: const EdgeInsets.only(top: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '지금까지 정리된 안건',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: WorkspaceColors.muted,
              ),
            ),
            const SizedBox(height: 10),
            for (final (i, a) in items.indexed)
              FadeSlideIn(
                key: ValueKey('preview-$i'),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: WorkspaceColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: WorkspaceColors.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.agenda,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: WorkspaceColors.ink,
                        ),
                      ),
                      if (a.content?.trim().isNotEmpty == true) ...[
                        const SizedBox(height: 6),
                        Text(
                          a.content!.trim(),
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            color: WorkspaceColors.ink,
                          ),
                        ),
                      ],
                      if (a.decision?.trim().isNotEmpty == true) ...[
                        const SizedBox(height: 6),
                        Text(
                          '결론: ${a.decision!.trim()}',
                          style: TextStyle(
                            fontSize: 13,
                            color: WorkspaceColors.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            if (drafting != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: WorkspaceColors.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        drafting.isEmpty ? '다음 안건을 쓰는 중' : '$drafting 정리 중',
                        style: TextStyle(
                          fontSize: 13,
                          color: WorkspaceColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
