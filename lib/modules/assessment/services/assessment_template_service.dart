import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/assessment_structure.dart';
import '../models/assessment_template.dart';

/// Stockage des formulaires (modèles).
class AssessmentTemplateService extends ChangeNotifier {
  static const _storageKey = 'assessment_templates';
  static const _defaultKey = 'default_template_id';
  static const _legacyKey = 'assessment_structure';
  static const _legacyDoneKey = 'assessment_legacy_imported';
  static const _assetPath = 'assets/assessment/assessment_structure.json';

  final List<AssessmentTemplate> _templates = [];
  String? _defaultTemplateId;
  bool _loaded = false;

  List<AssessmentTemplate> get templates => List.unmodifiable(_templates);
  String? get defaultTemplateId => _defaultTemplateId;

  AssessmentTemplate? getTemplate(String id) {
    for (final t in _templates) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<void> init() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_storageKey);
    if (stored != null) {
      _templates.addAll([
        for (final t in jsonDecode(stored) as List)
          AssessmentTemplate.fromJson(Map<String, dynamic>.from(t as Map)),
      ]);
    }
    _defaultTemplateId = prefs.getString(_defaultKey);
    await _recoverLegacyStructure(prefs);
    if (_templates.isEmpty) {
      final structure = await _assetStructure();
      if (structure != null) {
        _templates.add(
          AssessmentTemplate(
            name: 'Assessment IV - Modèle par défaut',
            description: structure.description,
            structure: structure,
          ),
        );
      }
    }
    if (getTemplate(_defaultTemplateId ?? '') == null) {
      _defaultTemplateId = _templates.isEmpty ? null : _templates.first.id;
    }
    _loaded = true;
    await _persist();
  }

  Future<AssessmentStructure?> _assetStructure() async {
    try {
      return AssessmentStructure.fromJson(
        jsonDecode(await rootBundle.loadString(_assetPath))
            as Map<String, dynamic>,
      );
    } catch (e) {
      debugPrint('Modèle par défaut illisible : $e');
      return null;
    }
  }

  /// L'ancien écran « Gérer la Structure » enregistrait ses modifications à
  /// part des modèles : on les récupère une fois si elles sont différentes.
  Future<void> _recoverLegacyStructure(SharedPreferences prefs) async {
    final legacy = prefs.getString(_legacyKey);
    if (legacy == null || (prefs.getBool(_legacyDoneKey) ?? false)) return;
    try {
      final structure = AssessmentStructure.fromJson(
        jsonDecode(legacy) as Map<String, dynamic>,
      );
      final asset = await _assetStructure();
      final known =
          listEquals(structure.themes, asset?.themes) ||
          _templates.any(
            (t) => listEquals(t.structure.themes, structure.themes),
          );
      if (!known && structure.themes.isNotEmpty) {
        _templates.add(
          AssessmentTemplate(
            name: 'Ancienne structure (récupérée)',
            structure: structure,
          ),
        );
      }
      await prefs.setBool(_legacyDoneKey, true);
    } catch (e) {
      debugPrint('Ancienne structure illisible : $e');
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode([for (final t in _templates) t.toJson()]),
    );
    if (_defaultTemplateId != null) {
      await prefs.setString(_defaultKey, _defaultTemplateId!);
    }
  }

  Future<void> _commit() {
    // Différé : une sauvegarde peut être déclenchée depuis un `dispose`.
    Future.microtask(notifyListeners);
    return _persist();
  }

  /// Ajoute ou remplace un formulaire.
  Future<void> save(AssessmentTemplate template) {
    final index = _templates.indexWhere((t) => t.id == template.id);
    if (index < 0) {
      _templates.add(template);
    } else {
      _templates[index] = template;
    }
    _defaultTemplateId ??= template.id;
    return _commit();
  }

  Future<AssessmentTemplate> create(String name) async {
    final template = AssessmentTemplate(
      name: name,
      structure: AssessmentStructure(title: name),
    );
    await save(template);
    return template;
  }

  Future<AssessmentTemplate> duplicate(AssessmentTemplate source) async {
    final copy = AssessmentTemplate(
      name: '${source.name} (copie)',
      description: source.description,
      structure: source.structure,
    );
    await save(copy);
    return copy;
  }

  Future<void> delete(String id) {
    _templates.removeWhere((t) => t.id == id);
    if (_defaultTemplateId == id) {
      _defaultTemplateId = _templates.isEmpty ? null : _templates.first.id;
    }
    return _commit();
  }

  Future<void> setDefault(String id) {
    _defaultTemplateId = id;
    return _commit();
  }

  String exportJson(AssessmentTemplate template) =>
      const JsonEncoder.withIndent('  ').convert(template.toJson());

  /// Accepte un modèle exporté ou une structure seule. N'écrase jamais un
  /// formulaire existant.
  Future<AssessmentTemplate> importJson(String source) async {
    final json = jsonDecode(source.replaceFirst('﻿', ''))
        as Map<String, dynamic>;
    AssessmentTemplate template;
    if (json.containsKey('structure')) {
      template = AssessmentTemplate.fromJson(json);
    } else {
      final structure = AssessmentStructure.fromJson(json);
      template = AssessmentTemplate(
        name: structure.title.isEmpty ? 'Formulaire importé' : structure.title,
        description: structure.description,
        structure: structure,
      );
    }
    if (getTemplate(template.id) != null) {
      template = AssessmentTemplate.fromJson(
        template.toJson()..['id'] = const Uuid().v4(),
      );
    }
    await save(template);
    return template;
  }
}
