import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/auth_redirect.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../core/utils/auth_broadcast.dart';
import '../../../shared/widgets/meetdocs_logo.dart';
import '../../../shared/widgets/motion.dart';

/// Firebase 기본 페이지에서 비밀번호를 바꾼 뒤 "계속"으로 오는 완료 안내.
/// 처음 열어 둔 MeetDocs 창("비밀번호를 잊었어요" 페이지)에 알려 그 창이 로그인으로 넘어가게 하고,
/// 이 창은 로그인 화면 대신 닫아도 된다는 안내만 보여 준다.
class PasswordChangedScreen extends ConsumerStatefulWidget {
  const PasswordChangedScreen({super.key, this.email});

  final String? email;

  @override
  ConsumerState<PasswordChangedScreen> createState() =>
      _PasswordChangedScreenState();
}

class _PasswordChangedScreenState extends ConsumerState<PasswordChangedScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(authBroadcastProvider).announcePasswordReset(widget.email ?? '');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WorkspaceColors.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: MeetDocsLogo(),
                  ),
                  const SizedBox(height: 48),
                  FadeSlideIn(
                    index: 0,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 72,
                        height: 72,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: WorkspaceColors.primarySoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          size: 36,
                          color: WorkspaceColors.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FadeSlideIn(
                    index: 1,
                    child: Text(
                      '비밀번호가 변경되었습니다!',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                        color: WorkspaceColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FadeSlideIn(
                    index: 2,
                    child: Text(
                      '처음 열어 둔 MeetDocs 창이 로그인 화면으로 넘어가요. '
                      '그 창에서 새 비밀번호로 로그인해 주세요. 이 창은 닫아도 돼요.',
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.5,
                        color: WorkspaceColors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  FadeSlideIn(
                    index: 3,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => context.go(
                          Uri(
                            path: loginPath,
                            queryParameters: {
                              if ((widget.email ?? '').isNotEmpty)
                                'email': widget.email!,
                              'reset': 'done',
                            },
                          ).toString(),
                        ),
                        child: const Text('이 창에서 로그인하기'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
