import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../auth/provider/auth_provider.dart' show dataScopeProvider;
import '../data/template_repository.dart';
import '../model/template_model.dart';

final templateRepositoryProvider = Provider<TemplateRepository>((ref) {
  // 로그인 사용자가 바뀌면 새로 만들어 이전 구독·권한 오류를 버린다.
  ref.watch(authUidProvider.select((v) => v.valueOrNull));
  return TemplateRepository(
    ref.watch(firestoreProvider),
    ref.watch(currentUserEmailProvider),
    scope: ref.watch(dataScopeProvider),
  );
});

final templatesProvider = StreamProvider<List<Template>>(
  (ref) => ref.watch(templateRepositoryProvider).watchAll(),
);
