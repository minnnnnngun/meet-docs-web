import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/auth_redirect.dart';
import '../../../core/utils/auth_broadcast.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../shared/widgets/meetdocs_logo.dart';
import '../../../shared/widgets/motion.dart';
import '../data/auth_repository.dart';
import '../provider/auth_provider.dart';

/// 비밀번호를 잊었을 때 재설정 메일을 받는 페이지.
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, this.initialEmail});

  /// 로그인 화면에서 입력해 둔 이메일.
  final String? initialEmail;

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  late final _email = TextEditingController(text: widget.initialEmail ?? '');
  bool _busy = false;
  String? _message;
  bool _isError = false;
  bool _changed = false;
  StreamSubscription<String>? _sub;
  Timer? _toLogin;

  @override
  void initState() {
    super.initState();
    // 메일 링크(다른 탭)에서 비밀번호를 바꾸면 여기서도 알리고 로그인으로 넘어간다.
    _sub = ref.read(authBroadcastProvider).passwordResets.listen((email) {
      if (!mounted || _changed) return;
      setState(() => _changed = true);
      _toLogin = Timer(const Duration(seconds: 2), () {
        if (!mounted) return;
        context.go(
          Uri(
            path: loginPath,
            queryParameters: {
              'email': email.isEmpty ? _email.text.trim() : email,
              'reset': 'done',
            },
          ).toString(),
        );
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _toLogin?.cancel();
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() {
        _message = '이메일을 입력해 주세요';
        _isError = true;
      });
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(authRepositoryProvider).sendPasswordReset(email);
      _message =
          '$email 로 재설정 메일을 보냈어요. 메일의 링크에서 새 비밀번호를 정한 뒤 로그인해 주세요. '
          '가입된 이메일일 때만 메일이 가요. 메일이 안 보이면 스팸함도 확인해 주세요.';
      _isError = false;
    } catch (error) {
      _message = authErrorMessage(error);
      _isError = true;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
                          Icons.lock_reset_rounded,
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
                      '비밀번호 재설정',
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
                      '가입한 이메일을 입력하면 새 비밀번호를 정할 수 있는 링크를 보내 드려요.',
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
                    child: TextField(
                      controller: _email,
                      autofocus: widget.initialEmail == null,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(labelText: '이메일'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FadeSlideIn(
                    index: 3,
                    child: FilledButton(
                      onPressed: _busy ? null : _send,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 52),
                      ),
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              '재설정 메일 보내기',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                  if (_changed) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: WorkspaceColors.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            color: WorkspaceColors.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '비밀번호가 변경되었습니다!',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: WorkspaceColors.primary,
                                  ),
                                ),
                                Text(
                                  '로그인 페이지로 넘어가요.',
                                  style: TextStyle(
                                    color: WorkspaceColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (_message != null) ...[
                    const SizedBox(height: 16),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _message!,
                        style: TextStyle(
                          height: 1.5,
                          color: _isError
                              ? WorkspaceColors.danger
                              : WorkspaceColors.primary,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FadeSlideIn(
                    index: 4,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => context.go(loginPath),
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text('로그인으로 돌아가기'),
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
