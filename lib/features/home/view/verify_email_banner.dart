import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/provider/auth_provider.dart';

/// 이메일 인증을 아직 안 한 계정(이메일로 가입한 직후). Google 계정은 항상 인증돼 있다.
final unverifiedEmailProvider = StreamProvider<String?>((ref) {
  final auth = ref.watch(firebaseAuthProvider);
  return auth.userChanges().map(
    (User? u) => u != null && !u.emailVerified ? (u.email ?? '') : null,
  );
});

/// 이메일 인증 전이면 안내하고, 메일 다시 보내기·"인증했어요"(새로 확인)를 제공한다.
class VerifyEmailBanner extends ConsumerStatefulWidget {
  const VerifyEmailBanner({super.key});

  @override
  ConsumerState<VerifyEmailBanner> createState() => _VerifyEmailBannerState();
}

class _VerifyEmailBannerState extends ConsumerState<VerifyEmailBanner> {
  bool _busy = false;
  String? _note;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _note = authErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.watch(unverifiedEmailProvider).valueOrNull;
    if (email == null) return const SizedBox.shrink();
    final repo = ref.read(authRepositoryProvider);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
      decoration: BoxDecoration(
        color: WorkspaceColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: WorkspaceColors.primary),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(
            Icons.mark_email_unread_outlined,
            color: WorkspaceColors.primary,
          ),
          Text(
            '$email 로 보낸 인증 메일의 링크를 눌러 주세요. 인증하면 팀원 기능을 쓸 수 있어요.',
            style: TextStyle(color: WorkspaceColors.ink),
          ),
          TextButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    await repo.resendVerification();
                    if (mounted) {
                      setState(() => _note = '인증 메일을 다시 보냈어요. 스팸함도 확인해 주세요.');
                    }
                  }),
            child: const Text('메일 다시 보내기'),
          ),
          FilledButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    final ok = await repo.refreshVerification();
                    if (!mounted) return;
                    if (ok) {
                      ref.invalidate(unverifiedEmailProvider);
                      ref.invalidate(authStatusProvider);
                    } else {
                      setState(
                        () => _note = '아직 인증되지 않았어요. 메일의 링크를 누른 뒤 다시 눌러 주세요.',
                      );
                    }
                  }),
            child: const Text('인증했어요'),
          ),
          if (_note != null)
            Text(_note!, style: TextStyle(color: WorkspaceColors.muted)),
        ],
      ),
    );
  }
}
