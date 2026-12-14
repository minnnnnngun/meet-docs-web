import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/router/app_router.dart';
import 'core/theme/theme_mode_provider.dart';
import 'core/theme/workspace_theme.dart';
import 'firebase_options.dart';

// 로컬 개발: flutter run -d chrome --dart-define=USE_EMULATORS=true
const _useEmulators = bool.fromEnvironment('USE_EMULATORS');

// App Check(reCAPTCHA Enterprise / Fraud Defense) 사이트 키. AI Logic 호출을 이 사이트에서 온 요청으로
// 제한한다. 빌드: flutter build web --dart-define=RECAPTCHA_SITE_KEY=<키>
// 사이트 키는 공개 값이다(비밀 키는 Firebase 콘솔에만 있다). AI Logic이 App Check를
// 강제하므로 기본값으로 넣어 두어 빌드 때 빠뜨리지 않게 한다.
const _recaptchaSiteKey = String.fromEnvironment(
  'RECAPTCHA_SITE_KEY',
  defaultValue: '6Lcp-EYuAAAAAF4fVIvu0XPx9b_pENWteWPt_rnE',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (_recaptchaSiteKey.isNotEmpty) {
    await FirebaseAppCheck.instance.activate(
      providerWeb: ReCaptchaEnterpriseProvider(_recaptchaSiteKey),
    );
  }
  if (_useEmulators) {
    await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
    FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8080);
  }
  runApp(const ProviderScope(child: MeetDocsApp()));
}

class MeetDocsApp extends ConsumerWidget {
  const MeetDocsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final dark = mode == ThemeMode.dark;
    // WorkspaceColors가 전역 getter라, 모드가 바뀌면 key로 트리 전체를 다시 만든다.
    return MaterialApp.router(
      key: ValueKey(mode),
      title: 'MeetDocs',
      debugShowCheckedModeBanner: false,
      theme: workspaceTheme(dark: dark),
      themeMode: mode,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
