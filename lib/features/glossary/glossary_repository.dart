import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase/data_scope.dart';
import '../../core/firebase/firebase_providers.dart';
import '../auth/provider/auth_provider.dart' show dataScopeProvider;

/// 공백 정리, 빈 값·중복 제거(처음 나온 순서 유지).
/// 저장할 수 있는 용어 수(보안 규칙과 같다).
const maxGlossaryTerms = 200;

List<String> normalizeTerms(Iterable<String> terms) {
  final seen = <String>{};
  return [
    for (final t in terms.map((t) => t.trim()))
      if (t.isNotEmpty && seen.add(t)) t,
  ].take(maxGlossaryTerms).toList();
}

/// 자주 쓰는 용어(사람·프로젝트 이름 등). 받아쓰기·정리 때 표기 힌트로 쓴다.
/// 팀은 settings/glossary를 함께 쓰고, 게스트는 users/{uid}/settings/glossary.
class GlossaryRepository {
  GlossaryRepository(this._db, {this.scope = const DataScope.team()});

  final FirebaseFirestore _db;
  final DataScope scope;

  DocumentReference<Map<String, dynamic>> get _doc =>
      scope.collection(_db, 'settings').doc('glossary');

  static List<String> _terms(DocumentSnapshot<Map<String, dynamic>> s) =>
      normalizeTerms(
        ((s.data()?['terms'] as List?) ?? const []).map((e) => '$e'),
      );

  Stream<List<String>> watch() => _doc.snapshots().map(_terms);

  Future<List<String>> load() async => _terms(await _doc.get());

  Future<void> save(List<String> terms) =>
      _doc.set({'terms': normalizeTerms(terms)});
}

final glossaryRepositoryProvider = Provider<GlossaryRepository>((ref) {
  ref.watch(authUidProvider.select((v) => v.valueOrNull));
  return GlossaryRepository(
    ref.watch(firestoreProvider),
    scope: ref.watch(dataScopeProvider),
  );
});

final glossaryProvider = StreamProvider<List<String>>(
  (ref) => ref.watch(glossaryRepositoryProvider).watch(),
);
