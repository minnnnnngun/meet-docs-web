import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// 테스트에서는 fake 인스턴스로 override한다.
final firestoreProvider = Provider<FirebaseFirestore>(
  (ref) => FirebaseFirestore.instance,
);

final firebaseAuthProvider = Provider<FirebaseAuth>(
  (ref) => FirebaseAuth.instance,
);

/// 로그인한 사용자의 이메일(소문자). 비로그인이면 null.
final currentUserEmailProvider = Provider<String? Function()>((ref) {
  final auth = ref.watch(firebaseAuthProvider);
  return () => auth.currentUser?.email?.toLowerCase();
});

/// 로그인한 사용자 uid(비로그인 null). 데이터 저장소가 이것을 지켜보므로
/// 로그인·로그아웃 때 Firestore 구독이 새로 시작되어 이전 권한 오류가 남지 않는다.
final authUidProvider = StreamProvider<String?>(
  (ref) =>
      ref.watch(firebaseAuthProvider).authStateChanges().map((u) => u?.uid),
);
