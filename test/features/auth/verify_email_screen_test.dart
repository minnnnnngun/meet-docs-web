import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/firebase/firebase_providers.dart';
import 'package:meet_docs_web/core/theme/workspace_theme.dart';
import 'package:meet_docs_web/features/auth/data/auth_repository.dart';
import 'package:meet_docs_web/features/auth/provider/auth_provider.dart';
import 'package:meet_docs_web/features/auth/view/verify_email_screen.dart';

class _Repo implements AuthRepository {
  bool verified = false;
  Object? resendError;
  final calls = <String>[];
  @override
  Future<void> resendVerification() async {
    calls.add('resend');
    if (resendError != null) throw resendError!;
  }

  @override
  Future<bool> refreshVerification() async {
    calls.add('refresh');
    return verified;
  }

  @override
  Future<void> signOut() async => calls.add('signOut');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Repo repo;

  Future<void> pump(WidgetTester tester, {DateTime? sentAt}) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    repo = _Repo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(
            MockFirebaseAuth(
              signedIn: true,
              mockUser: MockUser(email: 'a@b.com', isEmailVerified: false),
            ),
          ),
          authRepositoryProvider.overrideWithValue(repo),
          if (sentAt != null)
            verificationSentAtProvider.overrideWith((ref) => sentAt),
        ],
        child: MaterialApp(
          theme: workspaceTheme(),
          home: const VerifyEmailScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('보낸 이메일 주소를 보여 주고, "인증했어요"로 확인한다', (tester) async {
    await pump(tester);
    expect(find.textContaining('a@b.com'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '인증했어요'));
    await tester.pump();
    expect(repo.calls, contains('refresh'));
    expect(find.textContaining('아직 인증되지 않았어요'), findsOneWidget);
  });

  testWidgets('방금 보냈으면 60초 동안 다시 보내기를 막는다', (tester) async {
    await pump(tester, sentAt: DateTime.now());
    final resend = find.textContaining('메일 다시 보내기');
    expect(resend, findsOneWidget);
    expect(find.textContaining('초)'), findsOneWidget);
    await tester.tap(resend);
    await tester.pump();
    expect(repo.calls.where((c) => c == 'resend'), isEmpty);
  });

  testWidgets('다시 보내면 안내하고 잠시 막는다', (tester) async {
    await pump(tester);
    await tester.tap(find.textContaining('메일 다시 보내기'));
    await tester.pump();
    expect(repo.calls, contains('resend'));
    expect(find.textContaining('다시 보냈어요'), findsOneWidget);
    // 보낸 직후에는 60초 동안 막힌다.
    expect(find.textContaining('초)'), findsOneWidget);
  });

  testWidgets('Firebase가 막으면 스팸함을 확인하라고 알려 준다', (tester) async {
    await pump(tester);
    repo.resendError = FirebaseAuthException(code: 'too-many-requests');
    await tester.tap(find.textContaining('메일 다시 보내기'));
    await tester.pump();
    expect(find.textContaining('메일을 이미 보냈어요'), findsOneWidget);
  });

  testWidgets('몇 초마다 저절로 인증 여부를 확인한다', (tester) async {
    await pump(tester);
    repo.calls.clear();
    await tester.pump(const Duration(seconds: 6));
    expect(repo.calls, contains('refresh'));
  });

  testWidgets('다른 이메일로 가입하려면 로그아웃할 수 있다', (tester) async {
    await pump(tester);
    await tester.tap(find.text('다른 계정으로 로그인'));
    await tester.pump();
    expect(repo.calls, contains('signOut'));
  });
}
