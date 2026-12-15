import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/firebase/firebase_providers.dart';
import 'package:meet_docs_web/features/auth/data/auth_repository.dart';
import 'package:meet_docs_web/features/auth/provider/auth_provider.dart';
import 'package:meet_docs_web/features/home/view/verify_email_banner.dart';

class _Repo implements AuthRepository {
  _Repo(this.verified);
  bool verified;
  final calls = <String>[];
  @override
  Future<void> resendVerification() async => calls.add('resend');
  @override
  Future<bool> refreshVerification() async {
    calls.add('refresh');
    return verified;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<_Repo> pump(
    WidgetTester tester, {
    required bool emailVerified,
    bool refreshed = false,
  }) async {
    final repo = _Repo(refreshed);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(
            MockFirebaseAuth(
              signedIn: true,
              mockUser: MockUser(
                email: 'a@b.com',
                isEmailVerified: emailVerified,
              ),
            ),
          ),
          authRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(home: Scaffold(body: VerifyEmailBanner())),
      ),
    );
    await tester.pump();
    await tester.pump();
    return repo;
  }

  testWidgets('인증된 계정(Google 등)에게는 보이지 않는다', (tester) async {
    await pump(tester, emailVerified: true);
    expect(find.textContaining('인증'), findsNothing);
  });

  testWidgets('인증 전 계정에게 안내하고 메일을 다시 보낼 수 있다', (tester) async {
    final repo = await pump(tester, emailVerified: false);
    expect(find.textContaining('a@b.com'), findsOneWidget);
    await tester.tap(find.text('메일 다시 보내기'));
    await tester.pump();
    expect(repo.calls, ['resend']);
    expect(find.textContaining('다시 보냈어요'), findsOneWidget);
  });

  testWidgets('아직 인증 전이면 "인증했어요"를 눌러도 그대로 알려 준다', (tester) async {
    final repo = await pump(tester, emailVerified: false);
    await tester.tap(find.text('인증했어요'));
    await tester.pump();
    expect(repo.calls, ['refresh']);
    expect(find.textContaining('아직 인증되지 않았어요'), findsOneWidget);
  });
}
