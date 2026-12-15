import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../shared/widgets/meetdocs_logo.dart';
import '../../../shared/widgets/motion.dart';
import '../data/auth_repository.dart';
import '../provider/auth_provider.dart';

/// 다시 보내기 사이 최소 간격.
const resendCooldown = Duration(seconds: 60);

/// 이메일로 가입한 뒤 인증 메일의 링크를 누를 때까지 머무는 화면.
/// 몇 초마다 저절로 인증 여부를 확인하고, 인증되면 홈으로 넘어간다(라우터).
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  Timer? _poll;
  Timer? _tick;
  bool _busy = false;
  bool _checking = false;
  String? _note;
  bool _noteIsError = false;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _check());
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _remaining > Duration.zero) setState(() {});
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  Duration get _remaining {
    final sentAt = ref.read(verificationSentAtProvider);
    if (sentAt == null) return Duration.zero;
    final left = resendCooldown - DateTime.now().difference(sentAt);
    return left.isNegative ? Duration.zero : left;
  }

  void _say(String text, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _note = text;
      _noteIsError = error;
    });
  }

  /// 인증됐으면 상태를 다시 계산해 라우터가 홈으로 보내게 한다.
  Future<void> _check({bool manual = false}) async {
    if (_checking) return;
    _checking = true;
    try {
      final ok = await ref.read(authRepositoryProvider).refreshVerification();
      if (!mounted) return;
      if (ok) {
        ref.invalidate(authStatusProvider);
      } else if (manual) {
        _say('아직 인증되지 않았어요. 메일의 링크를 누른 뒤 다시 눌러 주세요.', error: true);
      }
    } catch (error) {
      if (manual) _say(authErrorMessage(error), error: true);
    } finally {
      _checking = false;
    }
  }

  Future<void> _resend() async {
    if (_busy || _remaining > Duration.zero) return;
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).resendVerification();
      ref.read(verificationSentAtProvider.notifier).state = DateTime.now();
      _say('인증 메일을 다시 보냈어요. 스팸함도 확인해 주세요.');
    } catch (error) {
      final blocked =
          error is FirebaseAuthException && error.code == 'too-many-requests';
      if (blocked) {
        // Firebase가 잠시 막은 상태 — 다시 보내기를 한동안 쉬게 한다.
        ref.read(verificationSentAtProvider.notifier).state = DateTime.now();
      }
      _say(
        blocked
            ? '메일을 이미 보냈어요. 스팸함을 확인하거나 몇 분 뒤 다시 보내 주세요.'
            : authErrorMessage(error),
        error: true,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(verificationSentAtProvider);
    final email = ref.watch(firebaseAuthProvider).currentUser?.email ?? '';
    final left = _remaining.inSeconds;

    return Scaffold(
      backgroundColor: WorkspaceColors.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: MeetDocsLogo(),
                  ),
                  const SizedBox(height: 48),
                  FadeSlideIn(
                    index: 0,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 72,
                        height: 72,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: WorkspaceColors.primarySoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.mark_email_unread_outlined,
                          size: 34,
                          color: WorkspaceColors.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FadeSlideIn(
                    index: 1,
                    child: Text(
                      '이메일을 인증해 주세요',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                        color: WorkspaceColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FadeSlideIn(
                    index: 2,
                    child: Text(
                      '$email 로 인증 메일을 보냈어요.\n'
                      '메일의 링크를 누르면 자동으로 넘어가요. 메일이 안 보이면 스팸함도 확인해 주세요.',
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.5,
                        color: WorkspaceColors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  FadeSlideIn(
                    index: 3,
                    child: FilledButton(
                      onPressed: () => _check(manual: true),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 52),
                      ),
                      child: const Text(
                        '인증했어요',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FadeSlideIn(
                    index: 3,
                    child: OutlinedButton(
                      onPressed: _busy || left > 0 ? null : _resend,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 52),
                      ),
                      child: Text(
                        left > 0 ? '메일 다시 보내기 ($left초)' : '메일 다시 보내기',
                      ),
                    ),
                  ),
                  if (_note != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      _note!,
                      style: TextStyle(
                        color: _noteIsError
                            ? WorkspaceColors.danger
                            : WorkspaceColors.primary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FadeSlideIn(
                    index: 4,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () =>
                            ref.read(authRepositoryProvider).signOut(),
                        child: const Text('다른 계정으로 로그인'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
