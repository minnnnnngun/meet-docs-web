import 'package:firebase_auth/firebase_auth.dart';

class AuthRepository {
  AuthRepository(this._auth);

  final FirebaseAuth _auth;

  /// 웹 전용: Google 계정 팝업 로그인. 매번 계정 선택 창을 띄워
  /// 권한 없는 계정에서 다른 계정으로 바꿀 수 있게 한다.
  Future<void> signInWithGoogle() async {
    final provider = GoogleAuthProvider()
      ..setCustomParameters({'prompt': 'select_account'});
    await _auth.signInWithPopup(provider);
  }

  Future<void> signOut() => _auth.signOut();
}
