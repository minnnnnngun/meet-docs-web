import 'package:firebase_auth/firebase_auth.dart';

/// 이 프로젝트는 메일 템플릿의 작업 URL을 바꿀 수 없어서, 링크는 Firebase 기본 페이지가
/// 처리한다. 대신 처리가 끝난 뒤 "계속"은 짧은 완료 안내(/password-changed)로 가서,
/// 처음 열어 둔 MeetDocs 창이 로그인으로 넘어가게 알린다.
ActionCodeSettings resetPasswordSettings(String origin, String email) =>
    ActionCodeSettings(
      url: Uri.parse(
        '$origin/password-changed',
      ).replace(queryParameters: {'email': email}).toString(),
      handleCodeInApp: false,
    );

ActionCodeSettings verifyEmailSettings(String origin) =>
    ActionCodeSettings(url: '$origin/', handleCodeInApp: false);

class AuthRepository {
  AuthRepository(this._auth, {String Function()? origin})
    : _origin = origin ?? (() => Uri.base.origin);

  final FirebaseAuth _auth;

  /// 지금 사이트 주소(예: https://meetdocs-team-1212.web.app).
  final String Function() _origin;

  /// 웹 전용: Google 계정 팝업 로그인. 매번 계정 선택 창을 띄워
  /// 권한 없는 계정에서 다른 계정으로 바꿀 수 있게 한다.
  Future<void> signInWithGoogle() async {
    final provider = GoogleAuthProvider()
      ..setCustomParameters({'prompt': 'select_account'});
    await _auth.signInWithPopup(provider);
  }

  Future<void> signInWithEmail(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email, password: password);

  /// 가입하고 바로 인증 메일을 보낸다. 인증 전에는 팀원으로 인정되지 않는다
  /// (firestore.rules의 email_verified 조건).
  Future<void> signUpWithEmail(String email, String password) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    await cred.user?.sendEmailVerification(verifyEmailSettings(_origin()));
  }

  Future<void> sendPasswordReset(String email) => _auth.sendPasswordResetEmail(
    email: email,
    actionCodeSettings: resetPasswordSettings(_origin(), email),
  );

  Future<void> resendVerification() async =>
      _auth.currentUser?.sendEmailVerification(verifyEmailSettings(_origin()));

  /// 메일의 링크를 누른 뒤 호출: 계정 정보와 로그인 토큰을 새로 받아
  /// 인증 여부를 반영한다. 인증됐으면 true.
  Future<bool> refreshVerification() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload();
    final fresh = _auth.currentUser;
    if (fresh?.emailVerified != true) return false;
    await fresh!.getIdToken(true);
    return true;
  }

  // ── 메일 링크 처리(/auth-action) ──

  /// 재설정 링크가 유효한지 확인하고 그 계정의 이메일을 돌려준다.
  Future<String> verifyResetCode(String code) =>
      _auth.verifyPasswordResetCode(code);

  Future<void> confirmReset(String code, String newPassword) =>
      _auth.confirmPasswordReset(code: code, newPassword: newPassword);

  /// 이메일 인증 링크의 코드를 적용한다.
  Future<void> applyEmailCode(String code) => _auth.applyActionCode(code);

  Future<void> signOut() => _auth.signOut();
}

/// 이메일 로그인 오류를 사용자에게 보여 줄 한국어 문구로.
String authErrorMessage(Object error) {
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' ||
      'invalid-login-credentials' => '이메일 또는 비밀번호가 맞지 않아요',
      'email-already-in-use' => '이미 가입된 이메일이에요. 로그인해 주세요',
      'weak-password' => '비밀번호는 6자 이상이어야 해요',
      'invalid-email' => '이메일 형식이 맞지 않아요',
      'missing-email' => '이메일을 입력해 주세요',
      'too-many-requests' => '시도가 너무 많아요. 잠시 후 다시 시도해 주세요',
      'user-disabled' => '사용이 중지된 계정이에요',
      'operation-not-allowed' => '이메일 로그인이 아직 켜져 있지 않아요. 관리자에게 알려 주세요',
      'network-request-failed' => '인터넷 연결을 확인해 주세요',
      'expired-action-code' || 'invalid-action-code' => '링크가 만료됐거나 이미 사용됐어요',
      _ => '로그인하지 못했어요. 다시 시도해 주세요',
    };
  }
  return '로그인하지 못했어요. 다시 시도해 주세요';
}
