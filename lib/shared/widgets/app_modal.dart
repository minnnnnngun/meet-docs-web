import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/workspace_theme.dart';

// ---------------------------------------------------------------------------
// MeetDocs 커스텀 모달 시스템
//
// 머티리얼 기본 AlertDialog/SimpleDialog 대신 앱 톤에 맞춘 모달을 제공한다.
//   - showAppModal      : 배경 블러 + 페이드/스케일 전환을 가진 모달 라우트
//   - AppModal          : 헤더(아이콘·제목·설명·닫기) + 본문 + 액션 바 셸
//   - AppModalButton    : primary / secondary / danger 세 가지 버튼
//   - showConfirmModal  : 확인·삭제용 단축 함수
//   - appModalField     : 모달 안 텍스트 필드 공통 데코레이션
// ---------------------------------------------------------------------------

// 테마(라이트/다크)가 바뀌면 값이 달라지므로 getter로 둔다(top-level final은 한 번만 계산된다).
Color get _brand => WorkspaceColors.primary;
Color get _brandSoft => WorkspaceColors.primarySoft;
Color get _danger => WorkspaceColors.danger;
Color get _dangerSoft => WorkspaceColors.dangerSoft;
Color get _ink => WorkspaceColors.ink;
Color get _line => WorkspaceColors.line;

/// 커스텀 모달 라우트. 배경을 흐리게 깔고 살짝 확대되며 나타난다.
Future<T?> showAppModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: barrierDismissible ? '닫기' : null,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (ctx, _, _) => builder(ctx),
    transitionBuilder: (ctx, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return AnimatedBuilder(
        animation: curved,
        builder: (_, _) {
          final t = curved.value;
          return Stack(
            children: [
              // 배경: 블러 + 어둡게
              Positioned.fill(
                child: IgnorePointer(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 4 * t, sigmaY: 4 * t),
                    child: ColoredBox(
                      color: const Color(
                        0xFF10151C,
                      ).withValues(alpha: 0.38 * t),
                    ),
                  ),
                ),
              ),
              Opacity(
                opacity: t.clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(0, 12 * (1 - t)),
                  child: Transform.scale(scale: 0.96 + 0.04 * t, child: child),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

/// 커스텀 모달 셸. [content]가 길면 내부에서 스크롤된다.
class AppModal extends StatelessWidget {
  final String title;
  final String? subtitle;

  /// 제목 왼쪽에 표시할 아이콘. 없으면 아이콘 칩 자체를 그리지 않는다.
  final IconData? icon;
  final Color? iconColor;

  final Widget? content;

  /// 하단 액션 바에 놓일 버튼들. 오른쪽 정렬된다.
  final List<Widget> actions;

  final double width;
  final double maxHeight;
  final bool showCloseButton;

  /// 본문을 스크롤 뷰로 감쌀지 여부. 자체 스크롤 위젯을 넣을 땐 false.
  final bool scrollable;

  const AppModal({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.content,
    this.actions = const [],
    this.width = 440,
    this.maxHeight = 640,
    this.showCloseButton = true,
    this.scrollable = true,
  });

  @override
  Widget build(BuildContext context) {
    final accent = iconColor ?? _brand;
    final body = content;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: width,
            constraints: BoxConstraints(maxHeight: maxHeight),
            decoration: BoxDecoration(
              color: WorkspaceColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _line),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1F1E1B3A),
                  blurRadius: 40,
                  offset: Offset(0, 18),
                ),
                BoxShadow(
                  color: Color(0x0F1E1B3A),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 헤더
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    24,
                    22,
                    showCloseButton ? 12 : 24,
                    0,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (icon != null) ...[
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: accent == _danger ? _dangerSoft : _brandSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(icon, size: 19, color: accent),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(
                                top: icon != null ? 6 : 0,
                              ),
                              child: Text(
                                title,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: _ink,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            if (subtitle != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                subtitle!,
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.5,
                                  color: WorkspaceColors.muted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (showCloseButton) ...[
                        const SizedBox(width: 8),
                        const _ModalCloseButton(),
                      ],
                    ],
                  ),
                ),

                // 본문
                if (body != null)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
                      child: scrollable
                          ? SingleChildScrollView(child: body)
                          : body,
                    ),
                  ),

                // 액션 바
                if (actions.isEmpty)
                  const SizedBox(height: 24)
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
                    child: OverflowBar(
                      alignment: MainAxisAlignment.end,
                      overflowAlignment: OverflowBarAlignment.end,
                      spacing: 8,
                      overflowSpacing: 8,
                      children: actions,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModalCloseButton extends StatelessWidget {
  const _ModalCloseButton();

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: '닫기',
      onPressed: () => Navigator.of(context).maybePop(),
      icon: const Icon(Icons.close_rounded, size: 18),
      color: WorkspaceColors.muted,
    );
  }
}

enum AppModalButtonVariant { primary, secondary, danger }

/// 모달의 기본, 보조 및 삭제 작업 버튼.
class AppModalButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final AppModalButtonVariant variant;
  final IconData? icon;
  final bool loading;

  const AppModalButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppModalButtonVariant.primary,
    this.icon,
    this.loading = false,
  });

  const AppModalButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
  }) : variant = AppModalButtonVariant.secondary;

  const AppModalButton.danger({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
  }) : variant = AppModalButtonVariant.danger;

  @override
  Widget build(BuildContext context) {
    final onTap = loading ? null : onPressed;
    final leading = loading
        ? const SizedBox.square(
            dimension: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : icon == null
        ? null
        : Icon(icon, size: 16);
    final content = Text(label);
    if (variant == AppModalButtonVariant.secondary) {
      return leading == null
          ? OutlinedButton(onPressed: onTap, child: content)
          : OutlinedButton.icon(
              onPressed: onTap,
              icon: leading,
              label: content,
            );
    }
    final style = variant == AppModalButtonVariant.danger
        ? FilledButton.styleFrom(
            backgroundColor: _danger,
            foregroundColor: Colors.white,
          )
        : null;
    return leading == null
        ? FilledButton(onPressed: onTap, style: style, child: content)
        : FilledButton.icon(
            onPressed: onTap,
            style: style,
            icon: leading,
            label: content,
          );
  }
}

/// 모달 본문 안 라벨. 텍스트 필드 위에 붙인다.
class AppModalLabel extends StatelessWidget {
  final String text;
  final bool optional;

  const AppModalLabel(this.text, {super.key, this.optional = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          text,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: WorkspaceColors.muted,
          ),
        ),
        if (optional) ...[
          const SizedBox(width: 6),
          Text(
            '선택',
            style: TextStyle(fontSize: 11.5, color: WorkspaceColors.muted),
          ),
        ],
      ],
    );
  }
}

/// 모달 안 텍스트 필드 공통 데코레이션.
InputDecoration appModalField({String? hintText}) {
  OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: color, width: width),
  );

  return InputDecoration(
    hintText: hintText,
    hintStyle: TextStyle(fontSize: 14, color: WorkspaceColors.muted),
    isDense: true,
    filled: true,
    fillColor: WorkspaceColors.soft,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: border(_line, 1),
    enabledBorder: border(_line, 1),
    focusedBorder: border(_brand, 1.5),
  );
}

/// 확인/삭제용 모달. 확인을 누르면 true.
Future<bool> showConfirmModal(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = '확인',
  String cancelLabel = '취소',
  bool danger = false,
  IconData? icon,
}) async {
  final result = await showAppModal<bool>(
    context: context,
    builder: (ctx) => AppModal(
      title: title,
      subtitle: message,
      icon:
          icon ??
          (danger ? Icons.delete_outline_rounded : Icons.help_outline_rounded),
      iconColor: danger ? _danger : _brand,
      width: 430,
      actions: [
        AppModalButton.secondary(
          label: cancelLabel,
          onPressed: () => Navigator.pop(ctx, false),
        ),
        AppModalButton(
          label: confirmLabel,
          variant: danger
              ? AppModalButtonVariant.danger
              : AppModalButtonVariant.primary,
          onPressed: () => Navigator.pop(ctx, true),
        ),
      ],
    ),
  );
  return result == true;
}

/// 리스트에서 하나를 고르는 모달의 항목 카드. 호버 시 테두리가 강조된다.
class AppModalListTile extends StatefulWidget {
  final IconData? icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const AppModalListTile({
    super.key,
    this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  @override
  State<AppModalListTile> createState() => _AppModalListTileState();
}

class _AppModalListTileState extends State<AppModalListTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: _hovered
                ? _brandSoft.withValues(alpha: 0.5)
                : WorkspaceColors.surface,
            border: Border.all(color: _hovered ? _brand : _line),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 18, color: _brand),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: _ink,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (widget.subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        widget.subtitle!,
                        style: TextStyle(
                          fontSize: 12,
                          color: WorkspaceColors.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: _hovered ? _brand : WorkspaceColors.line,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 모달 안에서 Enter로 확인 동작을 실행시키는 래퍼.
class AppModalSubmitOnEnter extends StatelessWidget {
  final VoidCallback onSubmit;
  final Widget child;

  const AppModalSubmitOnEnter({
    super.key,
    required this.onSubmit,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): onSubmit,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): onSubmit,
      },
      child: FocusScope(autofocus: true, child: child),
    );
  }
}
