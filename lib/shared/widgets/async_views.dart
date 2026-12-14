import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/network/error_message.dart';
import '../../core/theme/workspace_theme.dart';

/// 로딩 표시 — 4초 넘게 걸리면 연결을 기다리는 중이라는 안내를 덧붙인다.
class LoadingView extends StatefulWidget {
  final String? message;
  const LoadingView({super.key, this.message});

  @override
  State<LoadingView> createState() => _LoadingViewState();
}

class _LoadingViewState extends State<LoadingView> {
  bool _slow = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _slow = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 40,
            height: 40,
            child: CircularProgressIndicator(),
          ),
          const SizedBox(height: 20),
          Text(
            widget.message ?? '불러오는 중...',
            style: TextStyle(fontSize: 14, color: WorkspaceColors.muted),
          ),
          if (_slow) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: 300,
              child: Text(
                '시간이 조금 걸리고 있습니다. 인터넷 연결을 확인해 주세요.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: WorkspaceColors.muted,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 에러 표시 + 다시 시도 버튼.
class ErrorRetryView extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const ErrorRetryView({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: WorkspaceColors.muted,
            ),
            const SizedBox(height: 16),
            Text(
              friendlyError(error),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: WorkspaceColors.muted,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('다시 시도'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
