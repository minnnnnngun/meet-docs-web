// v13 (2026-12-21): hwpDefaults(직접 적기 칸에 미리 적어 둔 글)를 저장한다.
// v5 (2026-12-16): markdown 저장을 null-aware 표기('markdown': ?markdown)로 바꿨다(동작 같음).
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/firebase/data_scope.dart';
import '../model/hwp_form.dart';
import '../model/template_model.dart';

class TemplateRepository {
  TemplateRepository(
    this._db,
    this._currentEmail, {
    this.scope = const DataScope.team(),
  });

  final FirebaseFirestore _db;
  final String? Function() _currentEmail;
  final DataScope scope;

  CollectionReference<Map<String, dynamic>> get _templates =>
      scope.collection(_db, 'templates');

  Stream<List<Template>> watchAll() => _templates
      .orderBy('createdAt')
      .snapshots()
      .map((s) => s.docs.map(Template.fromFirestore).toList());

  Future<String> create({
    required String name,
    String? description,
    required List<String> agendaItems,
    required List<String> participants,
    String? markdown,
    Uint8List? hwpForm,
    Map<String, HwpFieldKind> hwpFields = const {},
    Map<String, String> hwpDefaults = const {},
    String? place,
    String? host,
    String? recorder,
  }) async {
    String? orNull(String? v) =>
        v == null || v.trim().isEmpty ? null : v.trim();
    final ref = _templates.doc();
    await ref.set({
      'name': name,
      'description': description,
      'agendaItems': agendaItems,
      'participants': participants,
      'markdown': ?markdown,
      'place': ?orNull(place),
      'host': ?orNull(host),
      'recorder': ?orNull(recorder),
      if (hwpForm != null) 'hwpForm': Blob(hwpForm),
      if (hwpForm != null)
        'hwpFields': {for (final e in hwpFields.entries) e.key: e.value.name},
      if (hwpForm != null && _clean(hwpDefaults).isNotEmpty)
        'hwpDefaults': _clean(hwpDefaults),
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': _currentEmail(),
    });
    return ref.id;
  }

  /// 템플릿을 고친다. 비운 칸과 빠진 양식은 지운다. 만든 사람·시각은 그대로 둔다.
  Future<void> update(
    String id, {
    required String name,
    required List<String> agendaItems,
    required List<String> participants,
    String? markdown,
    Uint8List? hwpForm,
    Map<String, HwpFieldKind> hwpFields = const {},
    Map<String, String> hwpDefaults = const {},
    String? place,
    String? host,
    String? recorder,
  }) {
    Object orDelete(String? v) =>
        v == null || v.trim().isEmpty ? FieldValue.delete() : v.trim();
    return _templates.doc(id).update({
      'name': name,
      'agendaItems': agendaItems,
      'participants': participants,
      'markdown': markdown ?? FieldValue.delete(),
      'place': orDelete(place),
      'host': orDelete(host),
      'recorder': orDelete(recorder),
      'hwpForm': hwpForm != null ? Blob(hwpForm) : FieldValue.delete(),
      'hwpFields': hwpForm != null
          ? {for (final e in hwpFields.entries) e.key: e.value.name}
          : FieldValue.delete(),
      'hwpDefaults': hwpForm != null && _clean(hwpDefaults).isNotEmpty
          ? _clean(hwpDefaults)
          : FieldValue.delete(),
    });
  }

  /// 빈 글을 뺀 칸 글(60칸, 칸마다 1000자까지).
  static Map<String, String> _clean(Map<String, String> m) => {
    for (final e in m.entries.take(60))
      if (e.value.trim().isNotEmpty)
        e.key: e.value.trim().length > 1000
            ? e.value.trim().substring(0, 1000)
            : e.value.trim(),
  };

  Future<void> delete(String id) => _templates.doc(id).delete();
}
