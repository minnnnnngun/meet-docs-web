// 디자인 확인용 화면 캡처. 일반 테스트(flutter test)에는 포함되지 않는다.
// 실행: flutter test test_screens --update-goldens  → test_screens/out/*.png
import 'dart:async';
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/auth/data/auth_repository.dart';
import 'package:meet_docs_web/features/auth/provider/auth_provider.dart';
import 'package:meet_docs_web/core/router/auth_redirect.dart';
import 'package:go_router/go_router.dart';
import 'package:meet_docs_web/core/firebase/firebase_providers.dart';
import 'package:meet_docs_web/core/router/app_router.dart';
import 'package:meet_docs_web/core/theme/theme_mode_provider.dart';
import 'package:meet_docs_web/core/theme/workspace_theme.dart';
import 'package:meet_docs_web/core/utils/clock_provider.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/meeting/provider/meeting_provider.dart';
import 'package:meet_docs_web/features/todo/model/todo_entry.dart';

Future<void> _font(String family, String path) async {
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
  await loader.load();
}

final _now = DateTime(2026, 12, 14, 10);

Future<FakeFirebaseFirestore> _seed() async {
  final db = FakeFirebaseFirestore();
  await db.doc('config/team').set({
    'emails': ['member@example.com'],
  });
  await db.doc('templates/t1').set({
    'name': '회의록 · 홍길동 외 2명',
    'agendaItems': <String>[],
    'participants': ['홍길동', '김철수', '이영희'],
    'createdAt': _now,
  });
  Future<void> meeting(
    String id,
    String title,
    MeetingStatus status,
    Duration ago, {
    Map<String, dynamic> extra = const {},
  }) => db.doc('meetings/$id').set({
    'title': title,
    'status': status.name,
    'sectionTitles': <String>[],
    'audioFileName': '$title.m4a',
    'createdAt': _now.subtract(ago),
    'updatedAt': _now.subtract(ago),
    ...extra,
  });
  await meeting(
    'm1',
    '12월 2주차 제품 회의',
    MeetingStatus.completed,
    const Duration(hours: 3),
    extra: {
      'participants': '홍길동, 김철수, 이영희',
      'rawText': '화자1: 이번 주 배포 일정부터 볼게요.\n화자2: 결제 모듈 테스트가 남았습니다.',
      'durationSec': 2460,
    },
  );
  final items = [
    AgendaItem(
      agenda: '배포 일정',
      order: 0,
      content: '결제 모듈 테스트 완료 후 금요일 배포로 합의.',
      discussions: ['QA 인력이 부족해 하루 지연 가능', '롤백 계획 문서화 필요'],
      decision: '12월 19일(금) 오후 배포',
      actionItems: ['롤백 절차 문서 작성', 'QA 일정 확정'],
      actionChecked: [true],
    ),
    AgendaItem(
      agenda: '신규 온보딩 화면',
      order: 1,
      content: '가입 단계를 3단계에서 2단계로 줄이는 시안 검토.',
      decision: 'B안으로 진행',
      actionItems: ['B안 프로토타입 공유'],
    ),
    AgendaItem(agenda: '팀 회고 방식', order: 2, decision: '격주 금요일로 변경'),
  ];
  for (final (i, it) in items.indexed) {
    await db.doc('meetings/m1/agendaItems/a$i').set(it.toFirestore());
  }
  await meeting(
    'm2',
    '디자인 리뷰',
    MeetingStatus.transcribing,
    const Duration(minutes: 2),
    extra: {
      'progress': {'done': 2, 'total': 5},
    },
  );
  await meeting(
    'm3',
    '마케팅 주간 회의',
    MeetingStatus.failed,
    const Duration(days: 1),
    extra: {'error': 'AI 사용 한도를 넘었습니다. 잠시 후 다시 시도해 주세요'},
  );
  return db;
}

class _FixedThemeStore implements ThemeStore {
  _FixedThemeStore(this.value);
  final String value;
  @override
  String? read() => value;
  @override
  void write(String v) {}
}

void main() {
  setUpAll(() async {
    final sdk = '${Platform.environment['HOME']}/development/flutter';
    await _font('Pretendard', 'fonts/PretendardVariable.ttf');
    await _font('NanumGothic', 'fonts/NanumGothic.ttf');
    await _font(
      'MaterialIcons',
      '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
  });

  Future<void> shoot(
    WidgetTester tester,
    String name,
    String location, {
    Size size = const Size(1440, 960),
    bool signedIn = true,
    bool verified = true,
    bool guest = false,
    String? tapText,
    String? thenTap,
    bool dark = false,
    bool loading = false,
  }) async {
    addTearDown(() => workspaceTheme(dark: false));
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await _seed();
    final auth = MockFirebaseAuth(
      signedIn: signedIn,
      mockUser: MockUser(
        email: 'member@example.com',
        uid: 'u1',
        isEmailVerified: verified,
      ),
    );
    late GoRouter router;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firestoreProvider.overrideWithValue(db),
          themeStoreProvider.overrideWithValue(
            _FixedThemeStore(dark ? 'dark' : 'light'),
          ),
          firebaseAuthProvider.overrideWithValue(auth),
          authRepositoryProvider.overrideWithValue(_ShotAuthRepo(auth)),
          clockProvider.overrideWith((ref) => Stream.value(_now)),
          if (loading) ...[
            meetingsWithAgendaProvider.overrideWith(
              (ref) => StreamController<List<Meeting>>().stream,
            ),
            todosProvider.overrideWith(
              (ref) => StreamController<List<TodoEntry>>().stream,
            ),
            meetingDetailProvider.overrideWith(
              (ref, id) => StreamController<Meeting>().stream,
            ),
          ],
          if (guest) ...[
            authStatusProvider.overrideWith(
              (ref) => Stream.value(AuthStatus.guest),
            ),
            guestRemainingProvider.overrideWith((ref) => Stream.value(2)),
          ],
        ],
        child: Consumer(
          builder: (context, ref, _) {
            router = ref.watch(routerProvider);
            return MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: workspaceTheme(dark: dark),
              routerConfig: router,
            );
          },
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    router.go(location);
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    if (tapText != null) {
      await tester.tap(find.text(tapText).first);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }
    if (thenTap != null) {
      await tester.tap(find.text(thenTap).first);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }
    // 그림(에셋)은 실제로 읽어 들여야 찍힌다.
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    // 등장 애니메이션(최대 약 0.6초)이 끝난 뒤 찍는다.
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('out/$name.png'),
    );
  }

  testWidgets('home', (t) => shoot(t, 'home', '/'));
  testWidgets('home-guest', (t) => shoot(t, 'home-guest', '/', guest: true));
  testWidgets(
    'home-mobile',
    (t) => shoot(t, 'home-mobile', '/', size: const Size(390, 844)),
  );
  testWidgets('history', (t) => shoot(t, 'history', '/history'));
  testWidgets(
    'loading-home',
    (t) => shoot(t, 'loading-home', '/', loading: true),
  );
  testWidgets(
    'loading-history',
    (t) => shoot(t, 'loading-history', '/history', loading: true),
  );
  testWidgets(
    'loading-detail',
    (t) => shoot(t, 'loading-detail', '/detail/m1', loading: true),
  );
  testWidgets(
    'dark-loading-home',
    (t) => shoot(t, 'dark-loading-home', '/', loading: true, dark: true),
  );
  testWidgets('todos', (t) => shoot(t, 'todos', '/todos'));
  testWidgets(
    'dark-todos',
    (t) => shoot(t, 'dark-todos', '/todos', dark: true),
  );
  testWidgets('templates', (t) => shoot(t, 'templates', '/templates'));
  testWidgets(
    'template-layout-modal',
    (t) => shoot(t, 'template-layout-modal', '/templates', tapText: '양식 보기'),
  );
  testWidgets('detail', (t) => shoot(t, 'detail', '/detail/m1'));
  testWidgets('edit', (t) => shoot(t, 'edit', '/edit/m1'));
  testWidgets('dark-home', (t) => shoot(t, 'dark-home', '/', dark: true));
  testWidgets(
    'dark-detail',
    (t) => shoot(t, 'dark-detail', '/detail/m1', dark: true),
  );
  testWidgets(
    'dark-templates',
    (t) => shoot(t, 'dark-templates', '/templates', dark: true),
  );
  testWidgets(
    'dark-history',
    (t) => shoot(t, 'dark-history', '/history', dark: true),
  );
  testWidgets(
    'dark-modal',
    (t) => shoot(t, 'dark-modal', '/templates', tapText: '양식 보기', dark: true),
  );
  testWidgets(
    'dark-login',
    (t) => shoot(t, 'dark-login', '/login', signedIn: false, dark: true),
  );
  testWidgets('result', (t) => shoot(t, 'result', '/result/m2'));
  testWidgets(
    'dark-failed',
    (t) => shoot(t, 'dark-failed', '/result/m3', dark: true),
  );
  testWidgets(
    'dark-result',
    (t) => shoot(t, 'dark-result', '/result/m2', dark: true),
  );
  testWidgets('result-done', (t) => shoot(t, 'result-done', '/result/m1'));
  testWidgets(
    'dark-template-menu',
    (t) =>
        shoot(t, 'dark-template-menu', '/', dark: true, tapText: '기본 회의록 양식'),
  );
  testWidgets(
    'dark-template-markdown',
    (t) => shoot(
      t,
      'dark-template-markdown',
      '/templates',
      dark: true,
      tapText: '템플릿 추가',
      thenTap: '마크다운으로 직접 만들기',
    ),
  );
  testWidgets(
    'dark-reset-password',
    (t) => shoot(
      t,
      'dark-reset-password',
      '/reset-password?email=member@example.com',
      signedIn: false,
      dark: true,
      tapText: '재설정 메일 보내기',
    ),
  );
  testWidgets(
    'dark-action-reset',
    (t) => shoot(
      t,
      'dark-action-reset',
      '/auth-action?mode=resetPassword&oobCode=x',
      signedIn: false,
      dark: true,
    ),
  );
  testWidgets(
    'dark-action-verify',
    (t) => shoot(
      t,
      'dark-action-verify',
      '/auth-action?mode=verifyEmail&oobCode=x',
      signedIn: false,
      dark: true,
    ),
  );
  testWidgets(
    'dark-login-changed',
    (t) => shoot(
      t,
      'dark-login-changed',
      '/login?email=member@example.com&reset=done',
      signedIn: false,
      dark: true,
    ),
  );
  testWidgets(
    'dark-password-changed',
    (t) => shoot(
      t,
      'dark-password-changed',
      '/password-changed?email=member@example.com',
      signedIn: false,
      dark: true,
    ),
  );
  testWidgets('login', (t) => shoot(t, 'login', '/login', signedIn: false));
  testWidgets(
    'dark-verify',
    (t) =>
        shoot(t, 'dark-verify', '/verify-email', verified: false, dark: true),
  );
  testWidgets(
    'dark-signup',
    (t) => shoot(t, 'dark-signup', '/signup', signedIn: false, dark: true),
  );
  testWidgets(
    'login-wide',
    (t) => shoot(
      t,
      'login-wide',
      '/login',
      signedIn: false,
      dark: true,
      size: const Size(1920, 1080),
    ),
  );
  testWidgets(
    'home-record',
    (t) => shoot(t, 'home-record', '/', tapText: '지금 녹음하기'),
  );
}

/// 메일 링크 처리 화면을 찍기 위한 가짜(링크 코드는 늘 유효).
class _ShotAuthRepo extends AuthRepository {
  _ShotAuthRepo(super.auth);
  @override
  Future<String> verifyResetCode(String code) async => 'member@example.com';
  @override
  Future<void> applyEmailCode(String code) async {}
  @override
  Future<bool> refreshVerification() async => false;
}
