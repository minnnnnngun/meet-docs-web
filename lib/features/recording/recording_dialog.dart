import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/error_message.dart';
import '../../core/theme/workspace_theme.dart';
import '../../core/utils/leave_guard.dart';
import '../processing/audio/audio_preparer.dart';
import 'audio_recorder.dart';

String _two(int n) => n.toString().padLeft(2, '0');

/// "회의 녹음 2026-12-14 09-05.webm"
String recordingFileName(DateTime t, String extension) =>
    '회의 녹음 ${t.year}-${_two(t.month)}-${_two(t.day)} '
    '${_two(t.hour)}-${_two(t.minute)}.$extension';

/// 녹음 창을 띄운다. 끝내면 녹음, 취소하면 null.
Future<RecordedAudio?> showRecordingDialog(BuildContext context) =>
    showDialog<RecordedAudio>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _RecordingDialog(),
    );

class _RecordingDialog extends ConsumerStatefulWidget {
  const _RecordingDialog();

  @override
  ConsumerState<_RecordingDialog> createState() => _RecordingDialogState();
}

class _RecordingDialogState extends ConsumerState<_RecordingDialog> {
  late final AudioRecorder _recorder = ref.read(audioRecorderProvider)();
  Timer? _timer;
  int _seconds = 0;
  bool _recording = false, _stopping = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      await _recorder.start();
      if (!mounted) return;
      setLeaveGuard(true);
      setState(() => _recording = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() => _seconds++);
        if (_seconds >= maxDurationSec) _stop(); // 2시간이면 자동으로 끝낸다.
      });
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  Future<void> _stop() async {
    if (_stopping) return;
    setState(() => _stopping = true);
    _timer?.cancel();
    try {
      final audio = await _recorder.stop();
      if (mounted) Navigator.of(context).pop(audio);
    } catch (e) {
      if (mounted) {
        setState(() {
          _stopping = false;
          _error = '녹음을 저장하지 못했습니다: ${friendlyError(e)}';
        });
      }
    } finally {
      setLeaveGuard(false);
    }
  }

  Future<void> _cancel() async {
    _timer?.cancel();
    await _recorder.cancel();
    setLeaveGuard(false);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final clock = '${_two(_seconds ~/ 60)}:${_two(_seconds % 60)}';
    final hours = _seconds ~/ 3600;
    return AlertDialog(
      title: const Text('회의 녹음'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              )
            else ...[
              Icon(
                Icons.fiber_manual_record,
                size: 28,
                color: _recording
                    ? const Color(0xFFE0457B)
                    : WorkspaceColors.line,
              ),
              const SizedBox(height: 8),
              Text(
                hours > 0 ? '$hours:$clock' : clock,
                style: textTheme.displaySmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _recording ? '녹음 중입니다. 이 탭을 닫지 마세요. (최대 2시간)' : '마이크를 준비하는 중…',
                textAlign: TextAlign.center,
                style: const TextStyle(color: WorkspaceColors.muted),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _stopping ? null : _cancel,
          child: const Text('취소'),
        ),
        if (_error == null)
          FilledButton.icon(
            onPressed: _recording && !_stopping ? _stop : null,
            icon: const Icon(Icons.stop),
            label: const Text('녹음 끝내기'),
          ),
      ],
    );
  }
}
