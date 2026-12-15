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

enum _Step { checking, form, done, failed, unknown }

/// 인증 메일·비밀번호 재설정 메일의 링크가 여는 페이지.
/// (Firebase 기본 처리 페이지 대신 MeetDocs 화면으로 보여 준다.)
class AuthActionScreen extends ConsumerStatefulWidget {
  const AuthActionScreen({super.key, this.mode, this.code});

  /// resetPassword 또는 verifyEmail.
  final String? mode;
  final String? code;

  @override
  ConsumerState<AuthActionScreen> createState() => _AuthActionScreenState();
}

class _AuthActionScreenState extends ConsumerState<AuthActionScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  _Step _step = _Step.checking;
  String _email = '';
  String? _error;
  bool _busy = false;
  bool _hide = true;
  Timer? _toLogin;

  bool get _isReset => widget.mode == 'resetPassword';
  bool get _isVerify => widget.mode == 'verifyEmail';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _toLogin?.cancel();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final code = widget.code;
    // 코드 없이 열림(예전 메일의 "계속" 버튼 등) — 로그인으로 보낸다(로그인 중이면 홈으로).
    if (widget.mode == null && (code == null || code.isEmpty)) {
      context.go(loginPath);
      return;
    }
    if ((!_isReset && !_isVerify) || code == null || code.isEmpty) {
      setState(() => _step = _Step.unknown);
      return;
    }
    final repo = ref.read(authRepositoryProvider);
    try {
      if (_isReset) {
        _email = await repo.verifyResetCode(code);
        _step = _Step.form;
      } else {
        await repo.applyEmailCode(code);
        // 같은 브라우저에서 로그인돼 있으면 인증 상태를 바로 반영한다.
        try {
          if (await repo.refreshVerification()) {
            ref.invalidate(authStatusProvider);
          }
        } catch (_) {}
        _step = _Step.done;
      }
    } catch (error) {
      _error = authErrorMessage(error);
      _step = _Step.failed;
    }
    if (mounted) setState(() {});
  }

  Future<void> _changePassword() async {
    if (_busy) return;
    final password = _password.text;
    final String? problem = password.length < 6
        ? '비밀번호는 6자 이상이어야 해요'
        : password != _confirm.text
        ? '비밀번호가 서로 달라요'
        : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .confirmReset(widget.code!, password);
      _step = _Step.done;
      // 처음 탭(비밀번호를 잊었어요 페이지)에도 알리고, 잠시 뒤 로그인으로.
      ref.read(authBroadcastProvider).announcePasswordReset(_email);
      _toLogin = Timer(const Duration(seconds: 3), _goLogin);
    } catch (error) {
      _error = authErrorMessage(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _goLogin() {
    if (!mounted) return;
    context.go(
      Uri(
        path: loginPath,
        queryParameters: {'email': _email, 'reset': 'done'},
      ).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final (
      IconData icon,
      Color tone,
      String title,
      String body,
    ) = switch (_step) {
      _Step.checking => (
        Icons.hourglass_top_rounded,
        WorkspaceColors.primary,
        _isReset ? '링크를 확인하고 있어요' : '이메일을 인증하고 있어요',
        '잠시만 기다려 주세요.',
      ),
      _Step.form => (
        Icons.lock_reset_rounded,
        WorkspaceColors.primary,
        '새 비밀번호 정하기',
        '$_email 계정에서 쓸 새 비밀번호를 입력해 주세요.',
      ),
      _Step.done when _isReset => (
        Icons.check_rounded,
        WorkspaceColors.primary,
        '비밀번호가 변경되었습니다!',
        '새 비밀번호로 로그인해 주세요. 잠시 뒤 로그인 페이지로 넘어가요.',
      ),
      _Step.done => (
        Icons.mark_email_read_outlined,
        WorkspaceColors.primary,
        '이메일 인증 완료',
        '인증이 끝났어요. 이제 MeetDocs를 쓸 수 있어요. '
            '가입하던 창이 열려 있다면 그 창도 곧 자동으로 넘어가요.',
      ),
      _Step.failed => (
        Icons.link_off_rounded,
        WorkspaceColors.danger,
        _error ?? '링크를 처리하지 못했어요',
        _isReset
            ? '재설정 메일을 다시 받아 가장 최근 메일의 링크를 눌러 주세요.'
            : '로그인한 뒤 인증 화면에서 메일을 다시 받아 주세요.',
      ),
      _Step.unknown => (
        Icons.help_outline_rounded,
        WorkspaceColors.muted,
        '처리할 수 없는 링크예요',
        '메일의 링크를 다시 눌러 보거나 로그인 화면으로 가 주세요.',
      ),
    };
    final soft = tone == WorkspaceColors.danger
        ? WorkspaceColors.dangerSoft
        : WorkspaceColors.primarySoft;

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
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    child: Column(
                      key: ValueKey(_step),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FadeSlideIn(
                          index: 0,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              width: 72,
                              height: 72,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: soft,
                                shape: BoxShape.circle,
                              ),
                              child: _step == _Step.checking
                                  ? SizedBox(
                                      width: 28,
                                      height: 28,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 3,
                                        color: tone,
                                      ),
                                    )
                                  : Icon(icon, size: 34, color: tone),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        FadeSlideIn(
                          index: 1,
                          child: Text(
                            title,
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
                            body,
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.5,
                              color: WorkspaceColors.muted,
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),
                        ..._actions(context),
                      ],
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

  List<Widget> _actions(BuildContext context) {
    Widget primary(String label, VoidCallback? onPressed) => FadeSlideIn(
      index: 3,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
        child: _busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );

    switch (_step) {
      case _Step.checking:
        return const [];
      case _Step.form:
        final eye = IconButton(
          tooltip: _hide ? '비밀번호 보기' : '비밀번호 숨기기',
          onPressed: () => setState(() => _hide = !_hide),
          icon: Icon(
            _hide ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          ),
        );
        return [
          FadeSlideIn(
            index: 3,
            child: TextField(
              controller: _password,
              autofocus: true,
              obscureText: _hide,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: '새 비밀번호',
                helperText: '6자 이상',
                suffixIcon: eye,
              ),
            ),
          ),
          const SizedBox(height: 22),
          FadeSlideIn(
            index: 3,
            child: TextField(
              controller: _confirm,
              obscureText: _hide,
              autofillHints: const [AutofillHints.newPassword],
              onSubmitted: (_) => _changePassword(),
              decoration: InputDecoration(
                labelText: '새 비밀번호 확인',
                suffixIcon: eye,
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                style: TextStyle(color: WorkspaceColors.danger),
              ),
            ),
          ],
          const SizedBox(height: 28),
          primary('비밀번호 바꾸기', _busy ? null : _changePassword),
        ];
      case _Step.done:
        return [
          if (_isReset)
            primary('지금 로그인하러 가기', _goLogin)
          else
            primary('MeetDocs 시작하기', () => context.go('/')),
        ];
      case _Step.failed:
        return [
          if (_isReset)
            primary('재설정 메일 다시 받기', () => context.go(resetPasswordPath))
          else
            primary('로그인 화면으로', () => context.go(loginPath)),
        ];
      case _Step.unknown:
        return [primary('로그인 화면으로', () => context.go(loginPath))];
    }
  }
}
