/// 로그인·팀원 여부에 따른 화면 접근 상태.
/// guest: 팀원 목록에 없는 사람 — 자기 데이터만 보는 체험 공간을 쓴다.
/// error: 팀원 여부를 확인하지 못함(네트워크 등) — 로그인 화면에서 다시 시도한다.
/// unverified: 이메일로 가입했지만 아직 인증 메일의 링크를 누르지 않음 — 인증 화면에만 머문다.
enum AuthStatus { loading, signedOut, unverified, guest, teamMember, error }

const loginPath = '/login';
const signupPath = '/signup';
const verifyEmailPath = '/verify-email';
const resetPasswordPath = '/reset-password';

/// 인증·재설정 메일의 링크가 오는 페이지. 로그인 상태와 상관없이 연다.
const authActionPath = '/auth-action';

/// Firebase 기본 페이지에서 비밀번호를 바꾼 뒤 "계속"이 여는 짧은 완료 안내.
const passwordChangedPath = '/password-changed';

/// GoRouter redirect 규칙. 이동할 경로를, 그대로면 null을 돌려준다.
/// 로그인이 필요하면 가려던 곳을 `from`에 담아 두고, 로그인 뒤 그리로 돌려보낸다.
String? authRedirect(AuthStatus status, Uri uri) {
  final onLogin =
      uri.path == loginPath ||
      uri.path == signupPath ||
      uri.path == resetPasswordPath;
  final onVerify = uri.path == verifyEmailPath;
  if (uri.path == authActionPath || uri.path == passwordChangedPath) {
    return null;
  }
  switch (status) {
    case AuthStatus.loading:
      return null;
    case AuthStatus.unverified:
      return onVerify ? null : verifyEmailPath;
    case AuthStatus.signedOut:
    case AuthStatus.error:
      if (onLogin) return null;
      if (onVerify) return loginPath;
      final target = uri.toString();
      return target == '/' || target.isEmpty
          ? loginPath
          : Uri(path: loginPath, queryParameters: {'from': target}).toString();
    case AuthStatus.guest:
    case AuthStatus.teamMember:
      if (onVerify) return '/';
      return onLogin ? _safeReturn(uri.queryParameters['from']) : null;
  }
}

/// 이 사이트 안의 경로만 허용한다(외부 주소·로그인 화면 제외).
String _safeReturn(String? from) {
  if (from == null ||
      !from.startsWith('/') ||
      from.startsWith('//') ||
      Uri.tryParse(from)?.path == loginPath) {
    return '/';
  }
  return from;
}
