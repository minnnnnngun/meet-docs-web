import 'package:firebase_core/firebase_core.dart';

import '../../features/processing/ai/errors.dart';

/// 예외를 화면에 보여 줄 한국어 문구로 바꾼다.
String friendlyError(Object e) {
  if (e is UserFacingException) return e.message;
  if (e is FirebaseException) {
    switch (e.code) {
      case 'permission-denied':
        return '접근 권한이 없습니다';
      case 'unavailable':
      case 'network-request-failed':
        return '서버에 연결할 수 없습니다. 인터넷 연결을 확인해 주세요';
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
        return '로그인 창이 닫혔습니다';
      case 'popup-blocked':
        return '브라우저가 로그인 창을 막았습니다. 팝업을 허용해 주세요';
      case 'not-found':
        return '대상을 찾을 수 없습니다';
    }
    return e.message ?? e.code;
  }
  return e.toString();
}
