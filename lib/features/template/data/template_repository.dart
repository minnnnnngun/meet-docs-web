import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/firebase/data_scope.dart';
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
  }) async {
    final ref = _templates.doc();
    await ref.set({
      'name': name,
      'description': description,
      'agendaItems': agendaItems,
      'participants': participants,
      if (markdown != null) 'markdown': markdown,
      'createdAt': FieldValue.serverTimestamp(),
      'createdBy': _currentEmail(),
    });
    return ref.id;
  }

  Future<void> delete(String id) => _templates.doc(id).delete();
}
