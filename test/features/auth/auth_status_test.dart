import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/firebase/firebase_providers.dart';
import 'package:meet_docs_web/core/router/auth_redirect.dart';
import 'package:meet_docs_web/features/auth/provider/auth_provider.dart';

Future<AuthStatus> _status({required bool verified}) async {
  final c = ProviderContainer(
    overrides: [
      firebaseAuthProvider.overrideWithValue(
        MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(email: 'a@b.com', isEmailVerified: verified),
        ),
      ),
      firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
    ],
  );
  addTearDown(c.dispose);
  return c.read(authStatusProvider.future);
}

void main() {
  test('이메일 인증 전 계정은 unverified', () async {
    expect(await _status(verified: false), AuthStatus.unverified);
  });

  test('인증된 계정은 팀 확인으로 넘어간다', () async {
    expect(await _status(verified: true), isNot(AuthStatus.unverified));
  });
}
