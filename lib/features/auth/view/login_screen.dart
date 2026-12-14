import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/error_message.dart';
import '../../../core/router/auth_redirect.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../shared/widgets/meetdocs_logo.dart';
import '../../../shared/widgets/motion.dart';
import '../provider/auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool _busy = false;

  Future<void> _signIn() async {
    if (_busy) return;
    setState(() => _busy = true);
    final repo = ref.read(authRepositoryProvider);
    try {
      await repo.signInWithGoogle();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('로그인 실패: ${friendlyError(error)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(authStatusProvider).valueOrNull;
    final failed = status == AuthStatus.error;

    final form = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FadeSlideIn(
          index: 0,
          child: Text(
            'MeetDocs에\n오신 걸 환영해요',
            style: TextStyle(
              fontSize: 46,
              height: 1.2,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.4,
              color: WorkspaceColors.ink,
            ),
          ),
        ),
        FadeSlideIn(
          index: 2,
          child: Text(
            '음성은 회의록으로,\n회의록은 할 일로',
            style: TextStyle(
              fontSize: 46,
              height: 1.2,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.4,
              color: WorkspaceColors.muted,
            ),
          ),
        ),
        const SizedBox(height: 44),
        if (failed) ...[
          Text(
            '팀원 여부를 확인하지 못했습니다. 인터넷 연결을 확인하고 다시 시도하세요.',
            style: TextStyle(color: WorkspaceColors.danger),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => ref.invalidate(authStatusProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('다시 시도'),
          ),
          const SizedBox(height: 12),
        ],
        FadeSlideIn(
          index: 4,
          child: OutlinedButton(
            onPressed: _busy ? null : _signIn,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 56),
              padding: const EdgeInsets.symmetric(horizontal: 26),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _GoogleG(),
                const SizedBox(width: 12),
                Text(
                  'Google로 계속하기',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: WorkspaceColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 28),
        FadeSlideIn(
          index: 5,
          child: Text(
            '팀원이 아니어도 체험해 볼 수 있어요.',
            style: TextStyle(fontSize: 15, color: WorkspaceColors.muted),
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: WorkspaceColors.canvas,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) {
            final wide = bounds.maxWidth >= 980;
            final hPad = wide ? 64.0 : 24.0;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 1480,
                    minHeight: bounds.maxHeight - 64,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const MeetDocsLogo(),
                      SizedBox(height: wide ? 0 : 40),
                      if (wide)
                        // 로고 아래 남은 높이의 가운데에 내용을 둔다.
                        SizedBox(
                          height: (bounds.maxHeight - 64 - 40).clamp(
                            560.0,
                            double.infinity,
                          ),
                          child: Row(
                            children: [
                              Expanded(flex: 4, child: form),
                              const SizedBox(width: 48),
                              // 미리보기는 760px 기준으로 그린 뒤 남은 자리에
                              // 맞게 통째로 키운다(글자·카드 비율 유지).
                              const Expanded(
                                flex: 7,
                                child: FadeSlideIn(
                                  index: 3,
                                  child: FittedBox(
                                    fit: BoxFit.contain,
                                    child: SizedBox(
                                      width: 760,
                                      child: _AppPreview(),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        form,
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Google 로고 대신 쓰는 G 글자(4색).
class _GoogleG extends StatelessWidget {
  const _GoogleG();

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (rect) => const SweepGradient(
        colors: [
          Color(0xFFEA4335),
          Color(0xFFFBBC05),
          Color(0xFF34A853),
          Color(0xFF4285F4),
          Color(0xFFEA4335),
        ],
      ).createShader(rect),
      child: const Text(
        'G',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// 오른쪽의 앱 미리보기(장식용, 항상 어두운 색).
class _AppPreview extends StatelessWidget {
  const _AppPreview();

  // 바깥 판: 라이트에선 검정, 다크에선 바탕보다 조금 밝은 회색 + 테두리.
  static Color get _bg =>
      WorkspaceColors.dark ? const Color(0xFF1C1C21) : const Color(0xFF111111);
  static const _panel = Color(0xFF1B1C1E);
  static const _line = Color(0xFF2C2D30);
  static const _text = Color(0xFFF1F1F1);
  static const _muted = Color(0xFF8A8B8F);

  @override
  Widget build(BuildContext context) {
    var cardIndex = 0;
    Widget card(String title, Color color, Widget? body, String foot) =>
        Expanded(
          child: FadeSlideIn(
            index: 5 + cardIndex++,
            child: Container(
              height: 196,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: _text,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                  Expanded(child: Center(child: body)),
                  Text(
                    foot,
                    style: const TextStyle(color: _muted, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ),
        );
    const nav = ['홈', '회의록 기록', '할 일', '회의 템플릿'];
    const terms = [
      ('청소년 문화센터', Color(0xFFE0734A)),
      ('법동', Color(0xFF6CCB8B)),
      ('서버비', Color(0xFF5B9BE6)),
    ];
    return ExcludeSemantics(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Container(
            decoration: BoxDecoration(
              color: _bg,
              borderRadius: BorderRadius.circular(32),
              border: WorkspaceColors.dark
                  ? Border.all(color: WorkspaceColors.line)
                  : null,
            ),
            padding: const EdgeInsets.all(44),
            child: Container(
              decoration: BoxDecoration(
                color: _panel,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _line),
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      width: 180,
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        border: Border(right: BorderSide(color: _line)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              MeetDocsMark(size: 20, inverted: true),
                              SizedBox(width: 8),
                              Text(
                                '우리 팀',
                                style: TextStyle(
                                  color: _text,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          for (final (i, label) in nav.indexed)
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 4),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: i == 0 ? const Color(0xFF2A2B2E) : null,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                label,
                                style: TextStyle(
                                  color: i == 0 ? _text : _muted,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          const SizedBox(height: 16),
                          const Text(
                            '자주 쓰는 용어',
                            style: TextStyle(color: _muted, fontSize: 10.5),
                          ),
                          const SizedBox(height: 10),
                          for (final (t, c) in terms)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Row(
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: c,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    t,
                                    style: const TextStyle(
                                      color: Color(0xFFCFCFD2),
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '안녕하세요',
                              style: TextStyle(
                                color: _text,
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Text(
                              '오늘은 어떤 회의를 정리할까요?',
                              style: TextStyle(
                                color: _muted,
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                card(
                                  '어제 회의\n결론 다시 보기',
                                  const Color(0xFF4A3628),
                                  null,
                                  '12월 14일',
                                ),
                                const SizedBox(width: 12),
                                card(
                                  '남은 할 일',
                                  const Color(0xFF232427),
                                  const CountUp(
                                    value: 14,
                                    style: TextStyle(
                                      color: Color(0xFF6CCB8B),
                                      fontSize: 38,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  '한 일 12개',
                                ),
                                const SizedBox(width: 12),
                                card(
                                  '기본 양식으로\n정리하기',
                                  const Color(0xFF263A2E),
                                  null,
                                  '안건 · 결론 · 기타',
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: _line),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.file_upload_outlined,
                                    size: 16,
                                    color: _muted,
                                  ),
                                  SizedBox(width: 10),
                                  Text(
                                    '음성 파일을 여기에 끌어다 놓으세요',
                                    style: TextStyle(
                                      color: _muted,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
