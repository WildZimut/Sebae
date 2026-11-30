import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/assessment_template.dart';
import '../models/assessment_structure.dart';
import '../models/theme.dart';
import '../models/question.dart';
import '../models/question_type.dart';

/// Service pour gérer les templates d'assessment
/// 
/// Ce service permet de:
/// - Lister tous les templates disponibles
/// - Créer, modifier, supprimer des templates
/// - Définir un template par défaut
/// - Exporter/Importer des templates
/// - Migrer l'ancienne structure unique vers un template
class AssessmentTemplateService extends ChangeNotifier {
  static const String _storageKey = 'assessment_templates';
  static const String _defaultTemplateKey = 'default_template_id';
  static const String _legacyStructureKey = 'assessment_structure';
  static const String _defaultAssetPath = 'assets/assessment/assessment_structure.json';

  List<AssessmentTemplate> _templates = [];
  bool _isLoading = false;
  String? _error;
  String? _defaultTemplateId;

  /// Liste de tous les templates
  List<AssessmentTemplate> get templates => List.unmodifiable(_templates);
  
  /// Indique si le chargement est en cours
  bool get isLoading => _isLoading;
  
  /// Dernière erreur rencontrée
  String? get error => _error;
  
  /// Vérifie si les templates sont chargés
  bool get isLoaded => _templates.isNotEmpty || !_isLoading;
  
  /// ID du template par défaut
  String? get defaultTemplateId => _defaultTemplateId;
  
  /// Template par défaut (ou null)
  AssessmentTemplate? get defaultTemplate {
    if (_defaultTemplateId == null) return null;
    try {
      return _templates.firstWhere((t) => t.id == _defaultTemplateId);
    } catch (_) {
      return null;
    }
  }

  /// Initialisation du service
  Future<void> init() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Charger les templates depuis le storage
      await _loadFromStorage();
      
      // Si aucun template, essayer de migrer depuis l'ancienne structure
      if (_templates.isEmpty) {
        await _migrateLegacyStructure();
      }
      
      // Si toujours vide, charger depuis l'asset par défaut
      if (_templates.isEmpty) {
        await _loadDefaultTemplate();
      }
      
      // Charger l'ID du template par défaut
      await _loadDefaultTemplateId();
      
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _error = 'Erreur lors du chargement: ${e.toString()}';
      notifyListeners();
      rethrow;
    }
  }

  /// Charger les templates depuis le storage
  Future<void> _loadFromStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(_storageKey);
    
    if (jsonString != null) {
      final List<dynamic> templatesJson = jsonDecode(jsonString);
      _templates = templatesJson
          .map((t) => AssessmentTemplate.fromJson(t as Map<String, dynamic>))
          .toList();
    } else {
      _templates = [];
    }
  }

  /// Charger l'ID du template par défaut
  Future<void> _loadDefaultTemplateId() async {
    final prefs = await SharedPreferences.getInstance();
    _defaultTemplateId = prefs.getString(_defaultTemplateKey);
  }

  /// Sauvegarder les templates dans le storage
  Future<void> _saveToStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = json.encode(_templates.map((t) => t.toJson()).toList());
    await prefs.setString(_storageKey, jsonString);
  }

  /// Sauvegarder l'ID du template par défaut
  Future<void> _saveDefaultTemplateId() async {
    final prefs = await SharedPreferences.getInstance();
    if (_defaultTemplateId != null) {
      await prefs.setString(_defaultTemplateKey, _defaultTemplateId!);
    } else {
      await prefs.remove(_defaultTemplateKey);
    }
  }

  /// Migrer l'ancienne structure unique vers un template
  Future<void> _migrateLegacyStructure() async {
    final prefs = await SharedPreferences.getInstance();
    final legacyJson = prefs.getString(_legacyStructureKey);
    
    if (legacyJson != null) {
      try {
        final structureJson = jsonDecode(legacyJson);
        final structure = AssessmentStructure.fromJson(
          structureJson as Map<String, dynamic>
        );
        
        // Créer un template par défaut avec la structure existante
        final defaultTemplate = AssessmentTemplate(
          name: 'Assessment par défaut',
          description: 'Template migre depuis l\'ancienne structure unique',
          structure: structure,
          isDefault: true,
          version: '1.0.0',
        );
        
        _templates.add(defaultTemplate);
        _defaultTemplateId = defaultTemplate.id;
        
        // Sauvegarder les templates
        await _saveToStorage();
        await _saveDefaultTemplateId();
        
        // Nettoyer l'ancienne structure (optionnel)
        // await prefs.remove(_legacyStructureKey);
        
        debugPrint('Migration de l\'ancienne structure vers un template effectuée avec succès.');
      } catch (e) {
        debugPrint('Erreur lors de la migration: $e');
      }
    }
  }

  /// Charger le template par défaut depuis les assets
  Future<void> _loadDefaultTemplate() async {
    try {
      final jsonString = await rootBundle.loadString(_defaultAssetPath);
      final structureJson = jsonDecode(jsonString);
      final structure = AssessmentStructure.fromJson(
        structureJson as Map<String, dynamic>
      );
      
      final defaultTemplate = AssessmentTemplate(
        name: 'Assessment IV - Modèle par défaut',
        description: 'Outil d\'évaluation des besoins, freins et opportunités pour les Ingénieurs des Ventes',
        structure: structure,
        isDefault: true,
        version: '1.0.0',
      );
      
      _templates.add(defaultTemplate);
      _defaultTemplateId = defaultTemplate.id;
      
      await _saveToStorage();
      await _saveDefaultTemplateId();
    } catch (e) {
      debugPrint('Erreur lors du chargement du template par défaut: $e');
    }
  }

  // ============================================
  // GESTION DES TEMPLATES
  // ============================================

  /// Obtenir tous les templates
  List<AssessmentTemplate> getAllTemplates() {
    return [..._templates]..sort((a, b) => a.name.compareTo(b.name));
  }

  /// Obtenir un template par son ID
  AssessmentTemplate? getTemplate(String templateId) {
    try {
      return _templates.firstWhere((t) => t.id == templateId);
    } catch (_) {
      return null;
    }
  }

  /// Obtenir la structure d'un template
  AssessmentStructure? getStructure(String templateId) {
    final template = getTemplate(templateId);
    return template?.structure;
  }

  /// Créer un nouveau template
  Future<AssessmentTemplate> createTemplate({
    required String name,
    String description = '',
    AssessmentStructure? structure,
    bool setAsDefault = false,
  }) async {
    // Si aucune structure n'est fournie, créer une structure vide
    final templateStructure = structure ?? AssessmentStructure(
      metadata: AssessmentMetadata(
        title: name,
        description: description,
        version: '1.0.0',
        created: DateTime.now(),
        source: 'template',
      ),
      themes: [],
      responseTypes: _getDefaultResponseTypes(),
    );
    
    final template = AssessmentTemplate(
      name: name,
      description: description,
      structure: templateStructure,
      isDefault: setAsDefault,
    );
    
    _templates.add(template);
    
    // Si setAsDefault, mettre à jour le template par défaut
    if (setAsDefault) {
      _defaultTemplateId = template.id;
      // Retirer le flag isDefault des autres templates
      for (final t in _templates.where((t) => t.id != template.id)) {
        _templates[_templates.indexOf(t)] = t.markAsNotDefault();
      }
    }
    
    await _saveToStorage();
    await _saveDefaultTemplateId();
    notifyListeners();
    
    return template;
  }

  /// Dupliquer un template existant
  Future<AssessmentTemplate> duplicateTemplate(String templateId, String newName) async {
    final template = getTemplate(templateId);
    if (template == null) {
      throw Exception('Template non trouvé: $templateId');
    }
    
    final duplicatedTemplate = AssessmentTemplate(
      name: newName,
      description: '${template.description} (copie)',
      structure: template.structure.copyWith(
        metadata: template.structure.metadata.copyWith(
          title: newName,
        ),
      ),
      version: template.version,
    );
    
    _templates.add(duplicatedTemplate);
    await _saveToStorage();
    notifyListeners();
    
    return duplicatedTemplate;
  }

  /// Modifier un template
  Future<AssessmentTemplate> updateTemplate(String templateId, {
    String? name,
    String? description,
    bool? setAsDefault,
  }) async {
    final index = _templates.indexWhere((t) => t.id == templateId);
    if (index < 0) {
      throw Exception('Template non trouvé: $templateId');
    }
    
    final updatedTemplate = _templates[index].copyWith(
      name: name ?? _templates[index].name,
      description: description ?? _templates[index].description,
      updated: DateTime.now(),
    );
    
    _templates[index] = updatedTemplate;
    
    // Gérer le template par défaut
    if (setAsDefault == true) {
      _defaultTemplateId = templateId;
      // Retirer le flag isDefault des autres templates
      for (final t in _templates.where((t) => t.id != templateId)) {
        _templates[_templates.indexOf(t)] = t.markAsNotDefault();
      }
    } else if (setAsDefault == false && _defaultTemplateId == templateId) {
      _defaultTemplateId = null;
    }
    
    await _saveToStorage();
    await _saveDefaultTemplateId();
    notifyListeners();
    
    return updatedTemplate;
  }

  /// Supprimer un template
  Future<bool> deleteTemplate(String templateId) async {
    final index = _templates.indexWhere((t) => t.id == templateId);
    if (index < 0) {
      return false;
    }
    
    // Ne pas supprimer le dernier template
    if (_templates.length == 1) {
      _error = 'Impossible de supprimer le dernier template.';
      notifyListeners();
      return false;
    }
    
    // Si c'est le template par défaut, le supprimer aussi
    if (_defaultTemplateId == templateId) {
      _defaultTemplateId = null;
    }
    
    _templates.removeAt(index);
    
    // Si on a supprimé le template par défaut, en définir un nouveau
    if (_defaultTemplateId == null && _templates.isNotEmpty) {
      _defaultTemplateId = _templates.first.id;
      _templates[0] = _templates[0].markAsDefault();
    }
    
    await _saveToStorage();
    await _saveDefaultTemplateId();
    notifyListeners();
    
    return true;
  }

  /// Définir le template par défaut
  Future<bool> setDefaultTemplate(String templateId) async {
    final template = getTemplate(templateId);
    if (template == null) {
      return false;
    }
    
    _defaultTemplateId = templateId;
    
    // Mettre à jour les templates
    for (final t in _templates) {
      _templates[_templates.indexOf(t)] = t.id == templateId 
          ? t.markAsDefault() 
          : t.markAsNotDefault();
    }
    
    await _saveToStorage();
    await _saveDefaultTemplateId();
    notifyListeners();
    
    return true;
  }

  /// Réorganiser les thèmes dans un template
  Future<bool> reorderTemplateThemes({
    required String templateId,
    required List<String> newOrder,
  }) async {
    final template = getTemplate(templateId);
    if (template == null) return false;
    
    final updatedStructure = template.structure.reorderThemes(newOrder);
    final updatedTemplate = template.copyWith(
      structure: updatedStructure,
      updated: DateTime.now(),
    );
    
    final index = _templates.indexWhere((t) => t.id == templateId);
    _templates[index] = updatedTemplate;
    
    await _saveToStorage();
    notifyListeners();
    
    return true;
  }

  // ============================================
  // GESTION DES THÈMES DANS UN TEMPLATE
  // ============================================

  /// Obtenir tous les thèmes d'un template
  List<Theme> getAllThemes(String templateId) {
    final template = getTemplate(templateId);
    if (template == null) return [];
    return template.sortedThemes;
  }

  /// Obtenir un thème par son ID dans un template
  Theme? getTheme(String templateId, String themeId) {
    final template = getTemplate(templateId);
    return template?.getTheme(themeId);
  }

  /// Ajouter un thème à un template
  Future<Theme> addTheme({
    required String templateId,
    required String title,
    String description = '',
    int? order,
  }) async {
    final template = getTemplate(templateId);
    if (template == null) {
      throw Exception('Template non trouvé: $templateId');
    }
    
    final newTheme = Theme(
      title: title,
      description: description,
      order: order ?? template.themeCount + 1,
    );
    
    final updatedStructure = template.structure.addTheme(newTheme);
    final updatedTemplate = template.copyWith(
      structure: updatedStructure,
      updated: DateTime.now(),
    );
    
    final index = _templates.indexWhere((t) => t.id == templateId);
    _templates[index] = updatedTemplate;
    
    await _saveToStorage();
    notifyListeners();
    
    return newTheme;
  }

  /// Modifier un thème dans un template
  Future<Theme> updateTheme({
    required String templateId,
    required String themeId,
    String? title,
    String? description,
    int? order,
  }) async {
    final template = getTemplate(templateId);
    if (template == null) {
      throw Exception('Template non trouvé: $templateId');
    }
    
    final updatedStructure = template.structure.updateTheme(themeId, Theme(
      id: themeId,
      title: title ?? template.structure.getTheme(themeId)?.title ?? '',
      description: description ?? template.structure.getTheme(themeId)?.description ?? '',
      order: order ?? template.structure.getTheme(themeId)?.order ?? 1,
      questions: template.structure.getTheme(themeId)?.questions ?? [],
    ));
    
    final updatedTemplate = template.copyWith(
      structure: updatedStructure,
      updated: DateTime.now(),
    );
    
    final index = _templates.indexWhere((t) => t.id == templateId);
    _templates[index] = updatedTemplate;
    
    await _saveToStorage();
    notifyListeners();
    
    return updatedStructure.getTheme(themeId)!;
  }

  /// Supprimer un thème d'un template
  Future<bool> deleteTheme({
    required String templateId,
    required String themeId,
  }) async {
    final template = getTemplate(templateId);
    if (template == null) return false;
    
    final updatedStructure = template.structure.removeTheme(themeId);
    final updatedTemplate = template.copyWith(
      structure: updatedStructure,
      updated: DateTime.now(),
    );
    
    final index = _templates.indexWhere((t) => t.id == templateId);
    _templates[index] = updatedTemplate;
    
    await _saveToStorage();
    notifyListeners();
    
    return true;
  }

  // ============================================
  // GESTION DES QUESTIONS DANS UN TEMPLATE
  // ============================================

  /// Obtenir toutes les questions d'un thème dans un template
  List<Question> getQuestionsByTheme(String templateId, String themeId) {
    final theme = getTheme(templateId, themeId);
    return theme?.questions ?? [];
  }

  /// Obtenir une question par son ID dans un template
  Question? getQuestion(String templateId, String questionId) {
    final template = getTemplate(templateId);
    return template?.structure.getQuestion(questionId);
  }

  /// Ajouter une question à un thème dans un template
  Future<Question> addQuestion({
    required String templateId,
    required String themeId,
    required String text,
    required QuestionType type,
    bool required = false,
    int? order,
    List<String>? options,
    num? min,
    num? max,
    Map<int, String>? labels,
    List<TableColumn>? columns,
    List<Map<String, dynamic>>? rows,
    String? placeholder,
    int? maxLength,
    String? trueLabel,
    String? falseLabel,
    String? defaultOption,
    int? minSelections,
    int? maxSelections,
  }) async {
    final template = getTemplate(templateId);
    if (template == null) {
      throw Exception('Template non trouvé: $templateId');
    }
    
    final theme = template.structure.getTheme(themeId);
    if (theme == null) {
      throw Exception('Thème non trouvé: $themeId');
    }
    
    final newQuestion = Question(
      text: text,
      type: type,
      required: required,
      order: order ?? theme.questionCount + 1,
      options: options,
      min: min,
      max: max,
      labels: labels,
      columns: columns,
      rows: rows,
      placeholder: placeholder,
      maxLength: maxLength,
      trueLabel: trueLabel,
      falseLabel: falseLabel,
      defaultOption: defaultOption,
      minSelections: minSelections,
      maxSelections: maxSelections,
    );
    
    final updatedTheme = theme.addQuestion(newQuestion);
    final updatedStructure = template.structure.updateTheme(themeId, updatedTheme);
    final updatedTemplate = template.copyWith(
      structure: updatedStructure,
      updated: DateTime.now(),
    );
    
    final index = _templates.indexWhere((t) => t.id == templateId);
    _templates[index] = updatedTemplate;
    
    await _saveToStorage();
    notifyListeners();
    
    return newQuestion;
  }

  /// Modifier une question dans un template
  Future<Question> updateQuestion({
    required String templateId,
    required String questionId,
    String? text,
    QuestionType? type,
    bool? required,
    int? order,
    List<String>? options,
    num? min,
    num? max,
    Map<int, String>? labels,
    List<TableColumn>? columns,
    List<Map<String, dynamic>>? rows,
    String? placeholder,
    int? maxLength,
    String? trueLabel,
    String? falseLabel,
    String? defaultOption,
    int? minSelections,
    int? maxSelections,
  }) async {
    final template = getTemplate(templateId);
    if (template == null) {
      throw Exception('Template non trouvé: $templateId');
    }
    
    final question = template.structure.getQuestion(questionId);
    if (question == null) {
      throw Exception('Question non trouvée: $questionId');
    }
    
    final updatedQuestion = question.copyWith(
      text: text ?? question.text,
      type: type ?? question.type,
      required: required ?? question.required,
      order: order ?? question.order,
      options: options ?? question.options,
      min: min ?? question.min,
      max: max ?? question.max,
      labels: labels ?? question.labels,
      columns: columns ?? question.columns,
      rows: rows ?? question.rows,
      placeholder: placeholder ?? question.placeholder,
      maxLength: maxLength ?? question.maxLength,
      trueLabel: trueLabel ?? question.trueLabel,
      falseLabel: falseLabel ?? question.falseLabel,
      defaultOption: defaultOption ?? question.defaultOption,
      minSelections: minSelections ?? question.minSelections,
      maxSelections: maxSelections ?? question.maxSelections,
    );
    
    // Trouver le thème qui contient la question
    String? themeId;
    for (final theme in template.structure.themes) {
      if (theme.hasQuestion(questionId)) {
        themeId = theme.id;
        break;
      }
    }
    
    if (themeId == null) {
      throw Exception('Thème non trouvé pour la question: $questionId');
    }
    
    final updatedTheme = template.structure.getTheme(themeId)!.updateQuestion(
      questionId,
      updatedQuestion
    );
    final updatedStructure = template.structure.updateTheme(themeId, updatedTheme);
    final updatedTemplate = template.copyWith(
      structure: updatedStructure,
      updated: DateTime.now(),
    );
    
    final index = _templates.indexWhere((t) => t.id == templateId);
    _templates[index] = updatedTemplate;
    
    await _saveToStorage();
    notifyListeners();
    
    return updatedQuestion;
  }

  /// Supprimer une question d'un template
  Future<bool> deleteQuestion({
    required String templateId,
    required String questionId,
  }) async {
    final template = getTemplate(templateId);
    if (template == null) return false;
    
    // Trouver le thème qui contient la question
    String? themeId;
    for (final theme in template.structure.themes) {
      if (theme.hasQuestion(questionId)) {
        themeId = theme.id;
        break;
      }
    }
    
    if (themeId == null) return false;
    
    final updatedTheme = template.structure.getTheme(themeId)!.removeQuestion(questionId);
    final updatedStructure = template.structure.updateTheme(themeId, updatedTheme);
    final updatedTemplate = template.copyWith(
      structure: updatedStructure,
      updated: DateTime.now(),
    );
    
    final index = _templates.indexWhere((t) => t.id == templateId);
    _templates[index] = updatedTemplate;
    
    await _saveToStorage();
    notifyListeners();
    
    return true;
  }

  // ============================================
  // EXPORT/IMPORT
  // ============================================

  /// Exporter un template en JSON
  String exportTemplate(String templateId) {
    final template = getTemplate(templateId);
    if (template == null) {
      throw Exception('Template non trouvé: $templateId');
    }
    return json.encode(template.toJson());
  }

  /// Importer un template depuis JSON
  Future<AssessmentTemplate> importTemplate(String jsonString) async {
    try {
      final templateJson = jsonDecode(jsonString);
      final template = AssessmentTemplate.fromJson(
        templateJson as Map<String, dynamic>
      );
      
      // Vérifier si un template avec le même ID existe déjà
      final existingIndex = _templates.indexWhere((t) => t.id == template.id);
      if (existingIndex >= 0) {
        // Mettre à jour le template existant
        _templates[existingIndex] = template;
      } else {
        // Ajouter le nouveau template
        _templates.add(template);
      }
      
      await _saveToStorage();
      notifyListeners();
      
      return template;
    } catch (e) {
      throw Exception('Erreur lors de l\'import du template: ${e.toString()}');
    }
  }

  /// Importer depuis un fichier asset
  Future<AssessmentTemplate> importFromAsset(String assetPath) async {
    final jsonString = await rootBundle.loadString(assetPath);
    return importTemplate(jsonString);
  }

  // ============================================
  // UTILITAIRES
  // ============================================

  /// Obtenir les types de réponses par défaut
  Map<String, ResponseTypeDefinition> _getDefaultResponseTypes() {
    return {
      'text': const ResponseTypeDefinition(
        description: 'Réponse en texte libre',
        validation: 'string',
      ),
      'number': const ResponseTypeDefinition(
        description: 'Réponse numérique',
        validation: 'number',
      ),
      'boolean': const ResponseTypeDefinition(
        description: 'Réponse oui/non',
        validation: 'boolean',
      ),
      'select': const ResponseTypeDefinition(
        description: 'Choix unique',
        validation: 'string',
      ),
      'multiselect': const ResponseTypeDefinition(
        description: 'Sélection multiple',
        validation: 'array',
      ),
      'checkbox': const ResponseTypeDefinition(
        description: 'Cases à cocher',
        validation: 'array',
      ),
      'scale': const ResponseTypeDefinition(
        description: 'Échelle de notation',
        validation: 'number',
      ),
      'ranking': const ResponseTypeDefinition(
        description: 'Classement',
        validation: 'object',
      ),
      'table': const ResponseTypeDefinition(
        description: 'Tableau',
        validation: 'array',
      ),
    };
  }
}
