import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/router/auth_redirect.dart';

String? go(AuthStatus s, String location) =>
    authRedirect(s, Uri.parse(location));

void main() {
  group('authRedirect', () {
    test('로그아웃 상태면 로그인으로, 원래 가려던 곳을 기억한다', () {
      expect(go(AuthStatus.signedOut, '/history'), '/login?from=%2Fhistory');
      expect(go(AuthStatus.signedOut, '/'), '/login');
    });

    test('회원가입 화면도 로그아웃 상태에서 그대로', () {
      expect(authRedirect(AuthStatus.signedOut, Uri.parse(signupPath)), isNull);
    });

    test('가입해서 로그인되면 회원가입 화면에서 홈으로', () {
      expect(authRedirect(AuthStatus.guest, Uri.parse(signupPath)), '/');
    });

    test('비밀번호 재설정 페이지는 로그아웃 상태에서 열리고, 로그인 상태면 홈으로', () {
      expect(
        authRedirect(AuthStatus.signedOut, Uri.parse(resetPasswordPath)),
        isNull,
      );
      expect(
        authRedirect(
          AuthStatus.signedOut,
          Uri.parse('$resetPasswordPath?email=a@b.com'),
        ),
        isNull,
      );
      expect(
        authRedirect(AuthStatus.teamMember, Uri.parse(resetPasswordPath)),
        '/',
      );
    });

    test('비밀번호 변경 완료 안내 페이지도 로그인 상태와 상관없이 열린다', () {
      final uri = Uri.parse('$passwordChangedPath?email=a%40b.com');
      for (final s in AuthStatus.values) {
        expect(authRedirect(s, uri), isNull, reason: '$s');
      }
    });

    test('메일 링크 처리 페이지는 로그인 상태와 상관없이 열린다', () {
      final uri = Uri.parse('$authActionPath?mode=verifyEmail&oobCode=x');
      for (final s in AuthStatus.values) {
        expect(authRedirect(s, uri), isNull, reason: '$s');
      }
    });

    test('이메일 인증 전이면 어디로 가든 인증 화면으로', () {
      expect(
        authRedirect(AuthStatus.unverified, Uri.parse('/history')),
        verifyEmailPath,
      );
      expect(
        authRedirect(AuthStatus.unverified, Uri.parse(signupPath)),
        verifyEmailPath,
      );
      expect(
        authRedirect(AuthStatus.unverified, Uri.parse(verifyEmailPath)),
        isNull,
      );
    });

    test('인증 화면: 로그아웃이면 로그인으로, 인증을 마치면 홈으로', () {
      expect(
        authRedirect(AuthStatus.signedOut, Uri.parse(verifyEmailPath)),
        loginPath,
      );
      expect(
        authRedirect(AuthStatus.teamMember, Uri.parse(verifyEmailPath)),
        '/',
      );
      expect(authRedirect(AuthStatus.guest, Uri.parse(verifyEmailPath)), '/');
    });

    test('로그인 화면은 그대로', () {
      expect(go(AuthStatus.signedOut, '/login'), isNull);
      expect(go(AuthStatus.signedOut, '/login?from=%2Fhistory'), isNull);
    });

    test('로그인하면 기억해 둔 곳으로 돌아간다', () {
      expect(
        go(AuthStatus.teamMember, '/login?from=%2Fdetail%2Fabc'),
        '/detail/abc',
      );
      expect(go(AuthStatus.guest, '/login?from=%2Fhistory'), '/history');
      expect(go(AuthStatus.guest, '/login'), '/');
    });

    test('외부 주소나 로그인 화면으로는 돌려보내지 않는다', () {
      expect(
        go(AuthStatus.teamMember, '/login?from=https%3A%2F%2Fevil.com'),
        '/',
      );
      expect(go(AuthStatus.teamMember, '/login?from=%2F%2Fevil.com'), '/');
      expect(go(AuthStatus.teamMember, '/login?from=%2Flogin'), '/');
    });

    test('로그인 상태에서 다른 화면은 그대로', () {
      expect(go(AuthStatus.teamMember, '/detail/abc'), isNull);
      expect(go(AuthStatus.guest, '/'), isNull);
    });

    test('확인 중에는 움직이지 않는다', () {
      expect(go(AuthStatus.loading, '/history'), isNull);
    });

    test('팀원 확인에 실패하면 로그인 화면(다시 시도)', () {
      expect(go(AuthStatus.error, '/history'), '/login?from=%2Fhistory');
      expect(go(AuthStatus.error, '/login'), isNull);
    });
  });
}
