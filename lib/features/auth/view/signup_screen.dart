import 'package:flutter/material.dart';

import 'login_screen.dart';

/// 회원가입 페이지. 로그인 화면과 같은 틀에 비밀번호 확인 칸을 더한다.
class SignupScreen extends StatelessWidget {
  const SignupScreen({super.key});

  @override
  Widget build(BuildContext context) => const LoginScreen(signUp: true);
}
