import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/provider/auth_provider.dart';
import '../../features/auth/view/login_screen.dart';
import '../../features/auth/view/auth_action_screen.dart';
import '../../features/auth/view/password_changed_screen.dart';
import '../../features/auth/view/reset_password_screen.dart';
import '../../features/auth/view/signup_screen.dart';
import '../../features/auth/view/verify_email_screen.dart';
import 'auth_redirect.dart';
import '../../features/home/view/home_screen.dart';
import '../../features/meeting/view/result_screen.dart';
import '../../features/meeting/view/detail_screen.dart';
import '../../features/meeting/view/minutes_edit_screen.dart';
import '../../features/history/view/history_screen.dart';
import '../../features/meeting/view/transcript_screen.dart';
import '../../features/template/view/template_screen.dart';
import '../../features/todo/view/todo_screen.dart';

// 애니메이션 없는 페이지 헬퍼
/// 화면 전환: 짧게 서서히 나타나며 살짝 올라온다(동작 줄이기면 바로 바뀜).
CustomTransitionPage _page(Widget child) {
  return CustomTransitionPage(
    child: child,
    transitionDuration: const Duration(milliseconds: 220),
    reverseTransitionDuration: Duration.zero,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
      final t = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: t,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.012),
            end: Offset.zero,
          ).animate(t),
          child: child,
        ),
      );
    },
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  // 로그인 상태가 바뀔 때마다 redirect를 다시 평가하게 한다.
  final refresh = ValueNotifier<AuthStatus>(AuthStatus.loading);
  ref.listen<AsyncValue<AuthStatus>>(
    authStatusProvider,
    (_, next) => refresh.value = next.valueOrNull ?? AuthStatus.loading,
    fireImmediately: true,
  );
  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) => authRedirect(refresh.value, state.uri),
    routes: [
      GoRoute(
        path: loginPath,
        pageBuilder: (context, state) => _page(
          LoginScreen(
            initialEmail: state.uri.queryParameters['email'],
            passwordChanged: state.uri.queryParameters['reset'] == 'done',
          ),
        ),
      ),
      GoRoute(
        path: signupPath,
        pageBuilder: (context, state) => _page(const SignupScreen()),
      ),
      GoRoute(
        path: passwordChangedPath,
        pageBuilder: (context, state) => _page(
          PasswordChangedScreen(email: state.uri.queryParameters['email']),
        ),
      ),
      GoRoute(
        path: authActionPath,
        pageBuilder: (context, state) => _page(
          AuthActionScreen(
            mode: state.uri.queryParameters['mode'],
            code: state.uri.queryParameters['oobCode'],
          ),
        ),
      ),
      GoRoute(
        path: resetPasswordPath,
        pageBuilder: (context, state) => _page(
          ResetPasswordScreen(initialEmail: state.uri.queryParameters['email']),
        ),
      ),
      GoRoute(
        path: verifyEmailPath,
        pageBuilder: (context, state) => _page(const VerifyEmailScreen()),
      ),
      GoRoute(
        path: '/',
        pageBuilder: (context, state) => _page(
          HomeScreen(templateId: state.uri.queryParameters['template']),
        ),
      ),
      GoRoute(
        path: '/agenda',
        redirect: (context, state) {
          final templateId = state.uri.queryParameters['template'];
          return templateId == null ? '/' : '/?template=$templateId';
        },
      ),
      GoRoute(
        path: '/templates',
        pageBuilder: (context, state) => _page(const TemplateScreen()),
      ),
      GoRoute(
        path: '/todos',
        pageBuilder: (context, state) => _page(const TodoScreen()),
      ),
      GoRoute(path: '/recording/:meetingId', redirect: (_, _) => '/'),
      GoRoute(
        path: '/result/:meetingId',
        pageBuilder: (context, state) =>
            _page(ResultScreen(meetingId: state.pathParameters['meetingId']!)),
      ),
      GoRoute(
        path: '/detail/:meetingId',
        pageBuilder: (context, state) =>
            _page(DetailScreen(meetingId: state.pathParameters['meetingId']!)),
      ),
      GoRoute(
        path: '/edit/:meetingId',
        pageBuilder: (context, state) => _page(
          MinutesEditScreen(meetingId: state.pathParameters['meetingId']!),
        ),
      ),
      GoRoute(
        path: '/history',
        pageBuilder: (context, state) => _page(const HistoryScreen()),
      ),
      GoRoute(path: '/audio', redirect: (_, _) => '/history'),
      GoRoute(
        path: '/transcript/:meetingId',
        pageBuilder: (context, state) => _page(
          TranscriptScreen(meetingId: state.pathParameters['meetingId']!),
        ),
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
