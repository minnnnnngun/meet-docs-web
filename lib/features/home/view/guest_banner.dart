import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/data_scope.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../auth/provider/auth_provider.dart';

/// 팀원이 아닌 사람에게 체험 모드와 오늘 남은 횟수를 알린다. 팀원에게는 보이지 않는다.
class GuestBanner extends ConsumerWidget {
  const GuestBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final remaining = ref.watch(guestRemainingProvider).valueOrNull;
    if (remaining == null) return const SizedBox.shrink();

    final quota = remaining > 0
        ? '오늘 $remaining건 남음'
        : '오늘 횟수를 모두 썼습니다. 내일 다시 이용해 주세요';
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: WorkspaceColors.primarySoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.science_outlined,
            color: WorkspaceColors.primaryDeep,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '체험 모드 · 내가 만든 회의록만 보이며, 하루 $guestDailyLimit건까지 만들 수 있어요 ($quota)',
              style: const TextStyle(color: WorkspaceColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}
