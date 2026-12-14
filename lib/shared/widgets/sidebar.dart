import 'package:flutter/material.dart';
import '../../core/theme/theme_mode_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'app_modal.dart';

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
    (Icons.description_outlined, '회의록 기록', '/history'),
    (Icons.checklist_outlined, '할 일', '/todos'),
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
      width: 226,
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
                child: TextButton(
                  onPressed: () => navigate('/'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    foregroundColor: WorkspaceColors.ink,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/meet-docs-icon.png',
                        width: 43,
                        height: 43,
                        excludeFromSemantics: true,
                      ),
                      const SizedBox(width: 8),
                      const Flexible(
                        child: Text(
                          'MeetDocs',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.7,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 29),
              FilledButton.icon(
                onPressed: () => navigate('/'),
                icon: const Icon(Icons.upload_file_outlined, size: 20),
                label: const Text('파일로 회의록 만들기'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
              ),
              const SizedBox(height: 20),
              for (final (icon, label, target) in destinations)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: ListTile(
                    leading: Icon(icon, size: 19),
                    title: Text(label),
                    minVerticalPadding: 8,
                    minTileHeight: 45,
                    horizontalTitleGap: 10,
                    dense: true,
                    selected: activePath == target,
                    selectedTileColor: WorkspaceColors.primarySoft,
                    selectedColor: WorkspaceColors.primary,
                    textColor: WorkspaceColors.muted,
                    iconColor: WorkspaceColors.muted,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    onTap: () => navigate(target),
                  ),
                ),
              const SizedBox(height: 12),
              Divider(height: 1, color: WorkspaceColors.line),
              const SizedBox(height: 8),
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
                    textColor: WorkspaceColors.muted,
                    iconColor: WorkspaceColors.muted,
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
                  textColor: WorkspaceColors.muted,
                  iconColor: WorkspaceColors.muted,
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
                    if (ok) await ref.read(authRepositoryProvider).signOut();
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
