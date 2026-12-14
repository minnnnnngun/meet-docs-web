import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/firebase/firebase_providers.dart';
import 'package:meet_docs_web/features/meeting/provider/meeting_provider.dart';

void main() {
  test('로그인 사용자가 바뀌면 저장소를 새로 만들어 이전 오류를 버린다', () async {
    final auth = MockFirebaseAuth();
    final container = ProviderContainer(
      overrides: [
        firebaseAuthProvider.overrideWithValue(auth),
        firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
      ],
    );
    addTearDown(container.dispose);
    container.listen(authUidProvider, (_, _) {});
    await container.read(authUidProvider.future);
    final before = container.read(meetingRepositoryProvider);

    await auth.signInWithCredential(null);
    await Future<void>.delayed(Duration.zero);
    await container.read(authUidProvider.future);

    expect(container.read(meetingRepositoryProvider), isNot(same(before)));
  });
}
