import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_broadcast_stub.dart'
    if (dart.library.js_interop) 'auth_broadcast_web.dart';

/// 같은 브라우저의 다른 탭에 로그인 관련 소식을 알린다.
/// 메일 링크(새 탭)에서 비밀번호를 바꾸면, 처음 탭의 "비밀번호를 잊었어요" 페이지가
/// 알아채고 로그인 페이지로 넘어가게 하는 데 쓴다.
abstract class AuthBroadcast {
  /// 다른 탭에서 비밀번호를 바꾼 계정의 이메일.
  Stream<String> get passwordResets;

  void announcePasswordReset(String email);

  void dispose();
}

/// 앱이 떠 있는 동안 하나의 채널을 계속 연다(화면이 바뀌어도 알림을 놓치지 않게).
final authBroadcastProvider = Provider<AuthBroadcast>((ref) {
  final b = createAuthBroadcast();
  ref.onDispose(b.dispose);
  return b;
});
