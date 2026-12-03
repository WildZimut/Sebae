import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/assessment_structure.dart';
import '../models/user_assessment.dart';
import 'assessment_template_service.dart';

/// Stockage des réponses des commerciaux.
class UserAssessmentService extends ChangeNotifier {
  static const _prefix = 'user_assessment_';

  final AssessmentTemplateService templates;
  final Map<String, UserAssessment> _items = {};
  bool _loaded = false;

  UserAssessmentService(this.templates);

  /// Réponses, les plus récentes en premier.
  List<UserAssessment> get all => _items.values.toList()
    ..sort((a, b) => b.assessmentDate.compareTo(a.assessmentDate));

  UserAssessment? get(String assessmentId) => _items[assessmentId];

  /// Formulaire correspondant à une réponse, ou `null` s'il a disparu.
  AssessmentStructure? structureFor(UserAssessment a) =>
      a.snapshot ?? _templateStructure(a.templateId);

  AssessmentStructure? _templateStructure(String id) => templates
      .getTemplate(id.isEmpty ? templates.defaultTemplateId ?? '' : id)
      ?.structure;

  Future<void> init() async {
    if (_loaded) return;
    await templates.init();
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys()) {
      if (!key.startsWith(_prefix)) continue;
      try {
        final a = UserAssessment.fromJson(
          jsonDecode(prefs.getString(key)!) as Map<String, dynamic>,
          _templateStructure,
        );
        _items[a.assessmentId] = a;
      } catch (e) {
        debugPrint('Réponse illisible ($key) : $e');
      }
    }
    _loaded = true;
    notifyListeners();
  }

  String _key(UserAssessment a) => '$_prefix${a.userId}_${a.assessmentId}';

  Future<void> save(UserAssessment a) async {
    _items[a.assessmentId] = a;
    final encoded = jsonEncode(a.toJson());
    // Différé : une sauvegarde peut être déclenchée depuis un `dispose`.
    Future.microtask(notifyListeners);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(a), encoded);
  }

  Future<void> delete(UserAssessment a) async {
    _items.remove(a.assessmentId);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(a));
  }

  /// Supprime un formulaire en figeant d'abord sa copie dans ses réponses.
  Future<void> deleteTemplate(String templateId) async {
    final structure = templates.getTemplate(templateId)?.structure;
    for (final a in _items.values.toList()) {
      if (a.templateId == templateId && a.snapshot == null) {
        a.snapshot = structure;
        await save(a);
      }
    }
    await templates.delete(templateId);
  }
}
