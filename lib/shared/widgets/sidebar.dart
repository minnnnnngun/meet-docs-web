import 'package:flutter/material.dart';
import '../../core/theme/theme_mode_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/processing/audio/audio_cache.dart';
import 'package:go_router/go_router.dart';
import 'app_modal.dart';
import 'meetdocs_logo.dart';

import '../../core/theme/workspace_theme.dart';
import '../../features/auth/provider/auth_provider.dart';

class WorkspaceScaffold extends StatelessWidget {
  const WorkspaceScaffold({super.key, required this.title, required this.body});

  final String title;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, bounds) {
        final desktop = bounds.maxWidth >= 920;
        return Scaffold(
          appBar: desktop
              ? null
              : AppBar(
                  backgroundColor: WorkspaceColors.soft,
                  surfaceTintColor: Colors.transparent,
                  centerTitle: false,
                  titleSpacing: 4,
                  title: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
          drawer: desktop
              ? null
              : Drawer(
                  width: 260,
                  backgroundColor: WorkspaceColors.soft,
                  child: SafeArea(child: Sidebar(inDrawer: true)),
                ),
          body: SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (desktop) const Sidebar(),
                Expanded(key: const ValueKey('workspace-content'), child: body),
              ],
            ),
          ),
        );
      },
    );
  }
}

class WorkspacePage extends StatelessWidget {
  const WorkspacePage({super.key, required this.child, this.maxWidth = 1280});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, bounds) {
        final narrow = bounds.maxWidth < 640;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            narrow ? 16 : 36,
            narrow ? 20 : 36,
            narrow ? 16 : 36,
            narrow ? 28 : 40,
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(width: maxWidth, child: child),
          ),
        );
      },
    );
  }
}

class Sidebar extends StatelessWidget {
  const Sidebar({super.key, this.inDrawer = false});

  final bool inDrawer;

  static const destinations = [
    (Icons.home_outlined, '홈', '/'),
    (Icons.description_outlined, '회의록 기록', '/history'),
    (Icons.check_box_outlined, '할 일', '/todos'),
    (Icons.dashboard_customize_outlined, '회의 템플릿', '/templates'),
  ];

  @override
  Widget build(BuildContext context) {
    final uri = GoRouterState.of(context).uri;
    final path = uri.path;
    final activePath =
        [
          '/detail/',
          '/transcript/',
          '/result/',
        ].any((prefix) => path.startsWith(prefix))
        ? '/history'
        : path;
    void navigate(String target) {
      if (inDrawer) Scaffold.of(context).closeDrawer();
      if (uri.toString() != target) context.go(target);
    }

    return Container(
      width: 250,
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(
            color: inDrawer ? Colors.transparent : WorkspaceColors.line,
          ),
        ),
      ),
      child: Material(
        color: WorkspaceColors.surface,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(14, 20, 14, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: InkWell(
                  onTap: () => navigate('/'),
                  borderRadius: BorderRadius.circular(10),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    child: MeetDocsLogo(),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              for (final (icon, label, target) in destinations)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: ListTile(
                    leading: Icon(icon, size: 19),
                    title: Text(
                      label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: activePath == target
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    minVerticalPadding: 8,
                    minTileHeight: 45,
                    horizontalTitleGap: 10,
                    dense: true,
                    selected: activePath == target,
                    selectedTileColor: WorkspaceColors.primarySoft,
                    selectedColor: WorkspaceColors.primary,
                    textColor: WorkspaceColors.ink,
                    iconColor: WorkspaceColors.ink,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    onTap: () => navigate(target),
                  ),
                ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.only(left: 14, bottom: 6),
                child: Text(
                  '설정',
                  style: TextStyle(fontSize: 12, color: WorkspaceColors.muted),
                ),
              ),
              Consumer(
                builder: (context, ref, _) {
                  final dark = ref.watch(themeModeProvider) == ThemeMode.dark;
                  return ListTile(
                    leading: Icon(
                      dark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                      size: 19,
                    ),
                    title: Text(dark ? '라이트 모드' : '다크 모드'),
                    minTileHeight: 45,
                    horizontalTitleGap: 10,
                    dense: true,
                    textColor: WorkspaceColors.ink,
                    iconColor: WorkspaceColors.ink,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    onTap: ref.read(themeModeProvider.notifier).toggle,
                  );
                },
              ),
              Consumer(
                builder: (context, ref, _) => ListTile(
                  leading: const Icon(Icons.logout, size: 19),
                  title: const Text('로그아웃'),
                  minTileHeight: 45,
                  horizontalTitleGap: 10,
                  dense: true,
                  textColor: WorkspaceColors.ink,
                  iconColor: WorkspaceColors.ink,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  onTap: () async {
                    final ok = await showConfirmModal(
                      context,
                      title: '로그아웃할까요?',
                      message: '처리 중인 회의가 있으면 중단됩니다.',
                      confirmLabel: '로그아웃',
                      icon: Icons.logout,
                    );
                    if (ok) {
                      // 공용 PC 대비: 재시도용으로 보관한 녹음을 먼저 지운다.
                      try {
                        await ref.read(audioCacheProvider).clear();
                      } catch (_) {}
                      await ref.read(authRepositoryProvider).signOut();
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
