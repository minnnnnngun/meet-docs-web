/// 로그인·팀원 여부에 따른 화면 접근 상태.
/// guest: 팀원 목록에 없는 사람 — 자기 데이터만 보는 체험 공간을 쓴다.
/// error: 팀원 여부를 확인하지 못함(네트워크 등) — 로그인 화면에서 다시 시도한다.
enum AuthStatus { loading, signedOut, guest, teamMember, error }

const loginPath = '/login';

/// GoRouter redirect 규칙. 이동할 경로를, 그대로면 null을 돌려준다.
String? authRedirect(AuthStatus status, String location) {
  final onLogin = location == loginPath;
  switch (status) {
    case AuthStatus.loading:
      return null;
    case AuthStatus.signedOut:
    case AuthStatus.error:
      return onLogin ? null : loginPath;
    case AuthStatus.guest:
    case AuthStatus.teamMember:
      return onLogin ? '/' : null;
  }
}
