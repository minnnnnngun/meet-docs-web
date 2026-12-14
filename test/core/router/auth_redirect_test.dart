import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/router/auth_redirect.dart';

void main() {
  group('authRedirect', () {
    test('signedOut이면 /history → /login', () {
      expect(authRedirect(AuthStatus.signedOut, '/history'), '/login');
    });

    test('signedOut이 이미 /login에 있으면 그대로', () {
      expect(authRedirect(AuthStatus.signedOut, '/login'), isNull);
    });

    test('게스트(팀원 아님)도 앱을 쓸 수 있다', () {
      expect(authRedirect(AuthStatus.guest, '/'), isNull);
      expect(authRedirect(AuthStatus.guest, '/login'), '/');
    });

    test('teamMember가 /login에 있으면 / 로', () {
      expect(authRedirect(AuthStatus.teamMember, '/login'), '/');
    });

    test('teamMember가 /detail/abc에 있으면 그대로', () {
      expect(authRedirect(AuthStatus.teamMember, '/detail/abc'), isNull);
    });

    test('loading이면 그대로', () {
      expect(authRedirect(AuthStatus.loading, '/history'), isNull);
    });

    test('확인 중 오류(error)면 /login에서 다시 시도하게 한다', () {
      expect(authRedirect(AuthStatus.error, '/history'), '/login');
      expect(authRedirect(AuthStatus.error, '/login'), isNull);
    });
  });
}
