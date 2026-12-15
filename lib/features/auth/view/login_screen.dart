import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/error_message.dart';
import '../../../core/router/auth_redirect.dart';
import '../../../core/utils/auth_broadcast.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../shared/widgets/meetdocs_logo.dart';
import '../../../shared/widgets/motion.dart';
import '../data/auth_repository.dart';
import '../provider/auth_provider.dart';
import 'rolling_showcase.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({
    super.key,
    this.signUp = false,
    this.initialEmail,
    this.passwordChanged = false,
  });

  /// true면 회원가입 페이지(비밀번호 확인 칸, 가입 버튼).
  final bool signUp;

  /// 이메일 칸에 미리 채울 값(비밀번호를 바꾸고 넘어올 때).
  final String? initialEmail;

  /// 비밀번호를 막 바꾸고 넘어왔으면 true — 안내를 보여 준다.
  final bool passwordChanged;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool _busy = false;

  // 이메일 로그인
  late final _email = TextEditingController(text: widget.initialEmail ?? '');
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool get _signUp => widget.signUp;
  bool _hidePassword = true;
  late String? _message = widget.passwordChanged
      ? '비밀번호가 변경되었습니다! 새 비밀번호로 로그인해 주세요.'
      : null;
  bool _messageIsError = false;

  @override
  void initState() {
    super.initState();
    if (widget.passwordChanged) _announceReset();
  }

  /// Firebase 기본 페이지에서 비밀번호를 바꾸고 "계속"으로 넘어온 경우:
  /// 처음 열어 둔 "비밀번호를 잊었어요" 창(같은 브라우저)에 알려 로그인으로 넘어가게 한다.
  void _announceReset() {
    final email = widget.initialEmail ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(authBroadcastProvider).announcePasswordReset(email);
    });
  }

  @override
  void didUpdateWidget(covariant LoginScreen old) {
    super.didUpdateWidget(old);
    // 이미 로그인 페이지가 떠 있는 채로 주소만 바뀌어도 안내와 이메일을 반영한다.
    if (widget.passwordChanged && !old.passwordChanged) {
      _message = '비밀번호가 변경되었습니다! 새 비밀번호로 로그인해 주세요.';
      _messageIsError = false;
      _announceReset();
    }
    final email = widget.initialEmail;
    if (email != null && email != old.initialEmail) _email.text = email;
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _say(String text, {bool error = false}) => setState(() {
    _message = text;
    _messageIsError = error;
  });

  Future<void> _submitEmail() async {
    if (_busy) return;
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.isEmpty) {
      _say('이메일과 비밀번호를 입력해 주세요', error: true);
      return;
    }
    if (_signUp && password != _confirm.text) {
      _say('비밀번호가 서로 달라요', error: true);
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final repo = ref.read(authRepositoryProvider);
    try {
      if (_signUp) {
        await repo.signUpWithEmail(email, password);
        ref.read(verificationSentAtProvider.notifier).state = DateTime.now();
        _say('$email 로 인증 메일을 보냈어요. 메일의 링크를 누르면 팀원 기능을 쓸 수 있어요(스팸함도 확인해 주세요).');
      } else {
        await repo.signInWithEmail(email, password);
      }
    } catch (error) {
      _say(authErrorMessage(error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 비밀번호 재설정 페이지로. 입력해 둔 이메일은 이어받는다.
  void _openResetPassword() {
    final email = _email.text.trim();
    context.go(
      Uri(
        path: resetPasswordPath,
        queryParameters: email.isEmpty ? null : {'email': email},
      ).toString(),
    );
  }

  Future<void> _signIn() async {
    if (_busy) return;
    setState(() => _busy = true);
    final repo = ref.read(authRepositoryProvider);
    try {
      await repo.signInWithGoogle();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('로그인 실패: ${friendlyError(error)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _emailForm(double k) {
    final g = 1 + (k - 1) * 0.5;
    InputDecoration deco(String label, {Widget? suffix}) => InputDecoration(
      labelText: label,
      suffixIcon: suffix,
      filled: true,
      fillColor: WorkspaceColors.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 420 * g),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              decoration: deco('이메일'),
            ),
            const SizedBox(height: 22),
            TextField(
              controller: _password,
              obscureText: _hidePassword,
              autofillHints: [
                _signUp ? AutofillHints.newPassword : AutofillHints.password,
              ],
              onSubmitted: (_) => _submitEmail(),
              decoration: deco(
                '비밀번호',
                suffix: IconButton(
                  tooltip: _hidePassword ? '비밀번호 보기' : '비밀번호 숨기기',
                  onPressed: () =>
                      setState(() => _hidePassword = !_hidePassword),
                  icon: Icon(
                    _hidePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
            ),
            if (_signUp) ...[
              const SizedBox(height: 22),
              TextField(
                controller: _confirm,
                obscureText: _hidePassword,
                autofillHints: const [AutofillHints.newPassword],
                onSubmitted: (_) => _submitEmail(),
                decoration: deco(
                  '비밀번호 확인',
                  suffix: IconButton(
                    tooltip: _hidePassword ? '비밀번호 보기' : '비밀번호 숨기기',
                    onPressed: () =>
                        setState(() => _hidePassword = !_hidePassword),
                    icon: Icon(
                      _hidePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
            ],
            if (_message != null) ...[
              const SizedBox(height: 12),
              Text(
                _message!,
                style: TextStyle(
                  color: _messageIsError
                      ? WorkspaceColors.danger
                      : WorkspaceColors.primary,
                ),
              ),
            ],
            const SizedBox(height: 32),
            FilledButton(
              onPressed: _busy ? null : _submitEmail,
              style: FilledButton.styleFrom(minimumSize: Size(0, 52 * g)),
              child: Text(
                _signUp ? '회원가입' : '로그인',
                style: TextStyle(fontSize: 16 * g, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _accountLinks(double k) => SizedBox(
    width: 420 * (1 + (k - 1) * 0.5),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _signUp ? '이미 계정이 있나요?' : '계정이 없나요?',
              style: TextStyle(color: WorkspaceColors.muted),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => context.go(_signUp ? loginPath : signupPath),
              child: Text(_signUp ? '로그인' : '회원가입'),
            ),
          ],
        ),
        if (!_signUp)
          TextButton(
            onPressed: _busy ? null : _openResetPassword,
            child: const Text('비밀번호를 잊었어요'),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(authStatusProvider).valueOrNull;
    final failed = status == AuthStatus.error;

    Widget buildForm(double k) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FadeSlideIn(
          index: 0,
          child: Text(
            _signUp ? 'MeetDocs\n계정 만들기' : 'MeetDocs에\n오신 걸 환영해요',
            style: TextStyle(
              fontSize: 40 * k,
              height: 1.2,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.2 * k,
              color: WorkspaceColors.ink,
            ),
          ),
        ),
        FadeSlideIn(
          index: 2,
          child: Text(
            '음성은 회의록으로,\n회의록은 할 일로',
            style: TextStyle(
              fontSize: 40 * k,
              height: 1.2,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.2 * k,
              color: WorkspaceColors.muted,
            ),
          ),
        ),
        SizedBox(height: 40 * k),
        if (failed) ...[
          Text(
            '팀원 여부를 확인하지 못했습니다. 인터넷 연결을 확인하고 다시 시도하세요.',
            style: TextStyle(color: WorkspaceColors.danger),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => ref.invalidate(authStatusProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('다시 시도'),
          ),
          const SizedBox(height: 12),
        ],
        FadeSlideIn(index: 3, child: _emailForm(k)),
        SizedBox(height: 20 * (1 + (k - 1) * 0.4)),
        FadeSlideIn(
          index: 4,
          child: SizedBox(
            width: 420 * (1 + (k - 1) * 0.5),
            child: Row(
              children: [
                Expanded(child: Divider(color: WorkspaceColors.line)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    '또는',
                    style: TextStyle(color: WorkspaceColors.muted),
                  ),
                ),
                Expanded(child: Divider(color: WorkspaceColors.line)),
              ],
            ),
          ),
        ),
        SizedBox(height: 20 * (1 + (k - 1) * 0.4)),
        FadeSlideIn(
          index: 4,
          child: SizedBox(
            width: 420 * (1 + (k - 1) * 0.5),
            child: OutlinedButton(
              onPressed: _busy ? null : _signIn,
              style: OutlinedButton.styleFrom(
                minimumSize: Size(0, 56 * (1 + (k - 1) * 0.5)),
                padding: EdgeInsets.symmetric(
                  horizontal: 26 * (1 + (k - 1) * 0.5),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.scale(
                    scale: 1 + (k - 1) * 0.5,
                    child: const _GoogleG(),
                  ),
                  SizedBox(width: 12 * (1 + (k - 1) * 0.8)),
                  Text(
                    'Google로 계속하기',
                    style: TextStyle(
                      fontSize: 17 * (1 + (k - 1) * 0.5),
                      fontWeight: FontWeight.w600,
                      color: WorkspaceColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        FadeSlideIn(index: 5, child: _accountLinks(k)),
        SizedBox(height: 18 * (1 + (k - 1) * 0.4)),
        FadeSlideIn(
          index: 5,
          child: Text(
            '팀원이 아니어도 체험해 볼 수 있어요.',
            style: TextStyle(
              fontSize: 15 * (1 + (k - 1) * 0.5),
              color: WorkspaceColors.muted,
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: WorkspaceColors.canvas,
      body: LayoutBuilder(
        builder: (context, bounds) {
          final wide = bounds.maxWidth >= 980;
          final left = SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: wide ? 72 : 24,
                vertical: 32,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: bounds.maxHeight - 64),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const MeetDocsLogo(),
                    SizedBox(height: wide ? 0 : 40),
                    if (wide)
                      ConstrainedBox(
                        // 화면 높이 안에서 세로 가운데. 내용이 더 길면 스크롤.
                        constraints: BoxConstraints(
                          minHeight: (bounds.maxHeight - 64 - 40).clamp(
                            0.0,
                            double.infinity,
                          ),
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 900),
                            // 제목("음성은 회의록으로,")이 한 줄에 들어가는 한 크게.
                            // 글자 크기 40 기준 폭이 약 290px.
                            child: buildForm(
                              ((bounds.maxWidth / 2 - 144) / 300).clamp(
                                1.0,
                                1.25,
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      buildForm(1),
                  ],
                ),
              ),
            ),
          );
          if (!wide) return left;
          return Row(
            children: [
              Expanded(child: left),
              const Expanded(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: FadeSlideIn(index: 3, child: _ShowcasePanel()),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

const _screens = ['home', 'history', 'todos', 'detail', 'templates'];

/// 오른쪽 절반: 앱 화면 그림이 두 줄로 흐르는 판.
class _ShowcasePanel extends StatelessWidget {
  const _ShowcasePanel();

  @override
  Widget build(BuildContext context) {
    final dark = WorkspaceColors.dark;
    final theme = dark ? 'dark' : 'light';
    final bg = dark ? const Color(0xFF16181B) : const Color(0xFFEFF5F1);
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          gradient: RadialGradient(
            center: const Alignment(0.6, -0.7),
            radius: 1.2,
            colors: [
              WorkspaceColors.primary.withValues(alpha: dark ? 0.22 : 0.16),
              bg,
            ],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 살짝 기울이고 키워서 판 가장자리까지 그림이 채워지게 한다.
            Transform.rotate(
              angle: -0.08,
              child: Transform.scale(
                scale: 1.3,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: RollingShowcase(
                    images: [
                      for (var i = 0; i < 10; i++)
                        'assets/showcase/${_screens[i % _screens.length]}-'
                            '$theme.webp',
                    ],
                  ),
                ),
              ),
            ),
            // 위아래를 바탕색으로 서서히 덮어 그림이 스며들듯 보이게 한다.
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      bg.withValues(alpha: 0.9),
                      bg.withValues(alpha: 0),
                      bg.withValues(alpha: 0),
                      bg.withValues(alpha: 0.97),
                      bg,
                    ],
                    stops: const [0, 0.18, 0.5, 0.78, 1],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 40,
              right: 40,
              bottom: 40,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '녹음 한 번이면 충분해요',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: WorkspaceColors.primary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '회의록, 결론, 할 일까지\n한 번에 정리돼요',
                    style: TextStyle(
                      fontSize: 30,
                      height: 1.3,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      color: WorkspaceColors.ink,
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

/// Google 로고 대신 쓰는 G 글자(4색).
class _GoogleG extends StatelessWidget {
  const _GoogleG();

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (rect) => const SweepGradient(
        colors: [
          Color(0xFFEA4335),
          Color(0xFFFBBC05),
          Color(0xFF34A853),
          Color(0xFF4285F4),
          Color(0xFFEA4335),
        ],
      ).createShader(rect),
      child: const Text(
        'G',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// 오른쪽의 앱 미리보기(장식용, 항상 어두운 색).
