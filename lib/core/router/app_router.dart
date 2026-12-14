import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/provider/auth_provider.dart';
import '../../features/auth/view/login_screen.dart';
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
CustomTransitionPage _noTransition(Widget child) {
  return CustomTransitionPage(
    child: child,
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        child,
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
        pageBuilder: (context, state) => _noTransition(const LoginScreen()),
      ),
      GoRoute(
        path: '/',
        pageBuilder: (context, state) => _noTransition(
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
        pageBuilder: (context, state) => _noTransition(const TemplateScreen()),
      ),
      GoRoute(
        path: '/todos',
        pageBuilder: (context, state) => _noTransition(const TodoScreen()),
      ),
      GoRoute(path: '/recording/:meetingId', redirect: (_, _) => '/'),
      GoRoute(
        path: '/result/:meetingId',
        pageBuilder: (context, state) => _noTransition(
          ResultScreen(meetingId: state.pathParameters['meetingId']!),
        ),
      ),
      GoRoute(
        path: '/detail/:meetingId',
        pageBuilder: (context, state) => _noTransition(
          DetailScreen(meetingId: state.pathParameters['meetingId']!),
        ),
      ),
      GoRoute(
        path: '/edit/:meetingId',
        pageBuilder: (context, state) => _noTransition(
          MinutesEditScreen(meetingId: state.pathParameters['meetingId']!),
        ),
      ),
      GoRoute(
        path: '/history',
        pageBuilder: (context, state) => _noTransition(const HistoryScreen()),
      ),
      GoRoute(path: '/audio', redirect: (_, _) => '/history'),
      GoRoute(
        path: '/transcript/:meetingId',
        pageBuilder: (context, state) => _noTransition(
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
