import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_assessment.dart';
import '../models/answer.dart';
import '../models/question_type.dart';
import '../models/assessment_structure.dart';
import 'assessment_structure_service.dart';
import 'assessment_template_service.dart';
import '../models/assessment_template.dart';


/// Service pour gérer les réponses des utilisateurs (IV)
/// 
/// Ce service permet de:
/// - Créer des assessments pour les IV
/// - Sauvegarder et charger les réponses
/// - Gérer le statut des assessments
/// - Calculer la progression
class UserAssessmentService extends ChangeNotifier {
  static const String _storagePrefix = 'user_assessment_';

  AssessmentStructureService? _structureService;
  AssessmentTemplateService? _templateService;

  /// Définir le service de structure (pour compatibilité ascendante)
  void setStructureService(AssessmentStructureService service) {
    _structureService = service;
  }
  
  /// Définir le service de templates
  void setTemplateService(AssessmentTemplateService service) {
    _templateService = service;
  }

  /// Initialisation du service
  Future<void> init() async {
    // Initialiser le service de structure s'il est défini
    if (_structureService != null) {
      await _structureService!.init();
    }
    
    // Initialiser le service de templates s'il est défini
    if (_templateService != null) {
      await _templateService!.init();
    }
  }
  
  /// Obtenir la structure pour un assessment donné (via templateId ou structureService)
  AssessmentStructure _getStructureForAssessment(UserAssessment assessment) {
    // Si templateService est disponible, utiliser le templateId de l'assessment
    if (_templateService != null && assessment.templateId.isNotEmpty) {
      final template = _templateService!.getTemplate(assessment.templateId);
      if (template != null) {
        return template.structure;
      }
    }
    
    // Sinon, utiliser l'ancien structureService
    if (_structureService != null) {
      return _structureService!.getStructure();
    }
    
    throw Exception('Aucun service de structure disponible');
  }
  
  /// Obtenir le service de structure (pour compatibilité ascendante)
  /// 
  /// NOTE: Cette méthode est obsolète. Utilisez plutôt _getStructureForAssessment
  /// pour obtenir la structure spécifique à un assessment.
  AssessmentStructureService get structureService {
    if (_structureService == null) {
      throw Exception('AssessmentStructureService non défini. Appeler setStructureService() d\'abord.');
    }
    return _structureService!;
  }
  
  /// Obtenir le service de templates
  AssessmentTemplateService? get templateService => _templateService;
  
  /// Obtenir un template par son ID
  AssessmentTemplate? getTemplate(String templateId) {
    return _templateService?.getTemplate(templateId);
  }
  
  /// Obtenir tous les templates
  List<AssessmentTemplate> getAllTemplates() {
    return _templateService?.getAllTemplates() ?? [];
  }


  // ============================================
  // GESTION DES ASSESSMENTS
  // ============================================

  /// Créer un nouvel assessment pour un utilisateur
  Future<UserAssessment> createAssessment({
    required String userId,
    String? assessmentId,
    required String templateId,
    String? ivName,
    DateTime? assessmentDate,
    AssessmentStatus status = AssessmentStatus.in_progress,
    String? notes,
  }) async {
    // Si aucun templateId n'est fourni et qu'il y a un template par défaut, l'utiliser
    final effectiveTemplateId = templateId.isNotEmpty 
        ? templateId 
        : _templateService?.defaultTemplateId ?? '';
    
    // Vérifier que le template existe (si templateService est disponible)
    if (_templateService != null && effectiveTemplateId.isNotEmpty) {
      final template = _templateService!.getTemplate(effectiveTemplateId);
      if (template == null) {
        throw Exception('Template non trouvé: $effectiveTemplateId');
      }
    }
    
    final assessment = UserAssessment(
      userId: userId,
      assessmentId: assessmentId,
      templateId: effectiveTemplateId,
      ivName: ivName,
      assessmentDate: assessmentDate,
      status: status,
      notes: notes,
    );

    await _saveAssessment(assessment);
    notifyListeners();

    return assessment;
  }

  /// Sauvegarder un assessment
  Future<void> _saveAssessment(UserAssessment assessment) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = json.encode(assessment.toJson());
    await prefs.setString(
      '$_storagePrefix${assessment.userId}_${assessment.assessmentId}',
      jsonString,
    );
  }

  /// Charger un assessment (utilise le template si disponible)
  Future<UserAssessment?> loadAssessment({
    required String userId,
    required String assessmentId,
  }) async {
    return loadAssessmentWithTemplate(userId: userId, assessmentId: assessmentId);
  }

  /// Charger un assessment avec le bon template
  Future<UserAssessment?> loadAssessmentWithTemplate({
    required String userId,
    required String assessmentId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_storagePrefix${userId}_$assessmentId';
    final jsonString = prefs.getString(key);

    if (jsonString == null) return null;

    final jsonData = jsonDecode(jsonString) as Map<String, dynamic>;
    final templateId = jsonData['templateId'] as String? ?? '';
    
    // Obtenir la bonne structure via le templateService
    AssessmentStructure? structure;
    if (_templateService != null && templateId.isNotEmpty) {
      final template = _templateService!.getTemplate(templateId);
      structure = template?.structure;
    }
    
    // Si pas de structure trouvée via template, utiliser l'ancienne méthode
    if (structure == null && _structureService != null) {
      structure = _structureService!.getStructure();
    }
    
    if (structure == null) {
      throw Exception('Aucune structure disponible pour charger l\'assessment');
    }
    
    return UserAssessment.fromJson(jsonData, structure);
  }
  
  /// Lister tous les assessments d'un utilisateur
  Future<List<UserAssessment>> listUserAssessments(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();
    
    final assessments = <UserAssessment>[];
    
    for (final key in keys) {
      if (key.startsWith('$_storagePrefix$userId')) {
        final jsonString = prefs.getString(key);
        if (jsonString != null) {
          try {
            final jsonData = jsonDecode(jsonString) as Map<String, dynamic>;
            final templateId = jsonData['templateId'] as String? ?? '';
            
            // Obtenir la structure appropriée
            AssessmentStructure? structure;
            if (_templateService != null && templateId.isNotEmpty) {
              final template = _templateService!.getTemplate(templateId);
              structure = template?.structure;
            }
            
            if (structure == null && _structureService != null) {
              structure = _structureService!.getStructure();
            }
            
            if (structure != null) {
              final assessment = UserAssessment.fromJson(jsonData, structure);
              assessments.add(assessment);
            }
          } catch (e) {
            debugPrint('Erreur lors du chargement de l\'assessment: $e');
          }
        }
      }
    }
    
    // Trier par date (plus récent en premier)
    assessments.sort((a, b) => b.assessmentDate.compareTo(a.assessmentDate));
    
    return assessments;
  }

  /// Lister tous les assessments
  Future<List<UserAssessment>> listAllAssessments() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();
    
    final assessments = <UserAssessment>[];
    
    for (final key in keys) {
      if (key.startsWith(_storagePrefix)) {
        final jsonString = prefs.getString(key);
        if (jsonString != null) {
          try {
            final jsonData = jsonDecode(jsonString) as Map<String, dynamic>;
            final templateId = jsonData['templateId'] as String? ?? '';
            
            // Obtenir la structure appropriée
            AssessmentStructure? structure;
            if (_templateService != null && templateId.isNotEmpty) {
              final template = _templateService!.getTemplate(templateId);
              structure = template?.structure;
            }
            
            if (structure == null && _structureService != null) {
              structure = _structureService!.getStructure();
            }
            
            if (structure != null) {
              final assessment = UserAssessment.fromJson(jsonData, structure);
              assessments.add(assessment);
            }
          } catch (e) {
            debugPrint('Erreur lors du chargement de l\'assessment: $e');
          }
        }
      }
    }
    
    // Trier par date (plus récent en premier)
    assessments.sort((a, b) => b.assessmentDate.compareTo(a.assessmentDate));
    
    return assessments;
  }

  /// Supprimer un assessment
  Future<bool> deleteAssessment({
    required String userId,
    required String assessmentId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_storagePrefix${userId}_$assessmentId';
    
    if (prefs.containsKey(key)) {
      await prefs.remove(key);
      notifyListeners();
      return true;
    }
    
    return false;
  }

  /// Supprimer tous les assessments d'un utilisateur
  Future<int> deleteAllUserAssessments(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys();
    
    int deletedCount = 0;
    for (final key in keys) {
      if (key.startsWith('$_storagePrefix$userId')) {
        await prefs.remove(key);
        deletedCount++;
      }
    }
    
    if (deletedCount > 0) {
      notifyListeners();
    }
    
    return deletedCount;
  }

  // ============================================
  // GESTION DES RÉPONSES
  // ============================================

  /// Sauvegarder une réponse à une question
  Future<bool> saveQuestionResponse({
    required String userId,
    required String assessmentId,
    required String themeId,
    required String questionId,
    required Answer answer,
  }) async {
    final assessment = await loadAssessment(
      userId: userId,
      assessmentId: assessmentId,
    );

    if (assessment == null) {
      return false;
    }

    final response = QuestionResponse(
      questionId: questionId,
      answer: answer,
    );

    final updatedAssessment = assessment.setQuestionResponse(themeId, response);
    await _saveAssessment(updatedAssessment);
    notifyListeners();

    return true;
  }

  /// Obtenir la réponse à une question
  Future<QuestionResponse?> getQuestionResponse({
    required String userId,
    required String assessmentId,
    required String themeId,
    required String questionId,
  }) async {
    final assessment = await loadAssessment(
      userId: userId,
      assessmentId: assessmentId,
    );

    return assessment?.getQuestionResponse(themeId, questionId);
  }

  /// Vérifier si une question a été répondue
  Future<bool> hasQuestionResponse({
    required String userId,
    required String assessmentId,
    required String themeId,
    required String questionId,
  }) async {
    return (await getQuestionResponse(
      userId: userId,
      assessmentId: assessmentId,
      themeId: themeId,
      questionId: questionId,
    )) != null;
  }

  /// Supprimer une réponse
  Future<bool> deleteQuestionResponse({
    required String userId,
    required String assessmentId,
    required String themeId,
    required String questionId,
  }) async {
    final assessment = await loadAssessment(
      userId: userId,
      assessmentId: assessmentId,
    );

    if (assessment == null) {
      return false;
    }

    final updatedAssessment = assessment.removeQuestionResponse(themeId, questionId);
    await _saveAssessment(updatedAssessment);
    notifyListeners();

    return true;
  }

  // ============================================
  // GESTION DU STATUT
  // ============================================

  /// Marquer un assessment comme terminé
  Future<bool> completeAssessment({
    required String userId,
    required String assessmentId,
  }) async {
    final assessment = await loadAssessment(
      userId: userId,
      assessmentId: assessmentId,
    );

    if (assessment == null) {
      return false;
    }

    final updatedAssessment = assessment.markAsCompleted();
    await _saveAssessment(updatedAssessment);
    notifyListeners();

    return true;
  }

  /// Marquer un assessment comme en cours
  Future<bool> setAssessmentInProgress({
    required String userId,
    required String assessmentId,
  }) async {
    final assessment = await loadAssessment(
      userId: userId,
      assessmentId: assessmentId,
    );

    if (assessment == null) {
      return false;
    }

    final updatedAssessment = assessment.markAsInProgress();
    await _saveAssessment(updatedAssessment);
    notifyListeners();

    return true;
  }

  /// Marquer un assessment comme revu
  Future<bool> setAssessmentReviewed({
    required String userId,
    required String assessmentId,
  }) async {
    final assessment = await loadAssessment(
      userId: userId,
      assessmentId: assessmentId,
    );

    if (assessment == null) {
      return false;
    }

    final updatedAssessment = assessment.markAsReviewed();
    await _saveAssessment(updatedAssessment);
    notifyListeners();

    return true;
  }

  /// Obtenir le statut d'un assessment
  Future<AssessmentStatus?> getAssessmentStatus({
    required String userId,
    required String assessmentId,
  }) async {
    final assessment = await loadAssessment(
      userId: userId,
      assessmentId: assessmentId,
    );

    return assessment?.status;
  }

  // ============================================
  // STATISTIQUES ET PROGRESSION
  // ============================================

  /// Calculer le pourcentage de complétion d'un assessment
  Future<double> getCompletionPercentage({
    required String userId,
    required String assessmentId,
  }) async {
    final assessment = await loadAssessment(
      userId: userId,
      assessmentId: assessmentId,
    );

    if (assessment == null) return 0.0;

    // Obtenir la structure via le template de l'assessment
    final structure = _getStructureForAssessment(assessment);
    final totalQuestions = structure.allQuestions.length;
    
    if (totalQuestions == 0) return 100.0;

    int answeredCount = 0;
    for (final themeResponse in assessment.themeResponses) {
      answeredCount += themeResponse.responses.length;
    }

    return (answeredCount / totalQuestions) * 100;
  }

  /// Obtenir le nombre de questions répondues
  Future<int> getAnsweredQuestionCount({
    required String userId,
    required String assessmentId,
  }) async {
    final assessment = await loadAssessment(
      userId: userId,
      assessmentId: assessmentId,
    );

    if (assessment == null) return 0;

    int count = 0;
    for (final themeResponse in assessment.themeResponses) {
      count += themeResponse.responses.length;
    }
    return count;
  }

  /// Obtenir le nombre total de questions pour un assessment spécifique
  Future<int> getTotalQuestionCount(String userId, String assessmentId) async {
    final assessment = await loadAssessment(
      userId: userId,
      assessmentId: assessmentId,
    );
    
    if (assessment == null) return 0;
    
    final structure = _getStructureForAssessment(assessment);
    return structure.allQuestions.length;
  }
  
  /// Obtenir le nombre total de questions (pour compatibilité ascendante - utilise le template par défaut)
  int getTotalQuestionCountSync() {
    if (_templateService != null && _templateService!.defaultTemplateId != null) {
      final template = _templateService!.getTemplate(_templateService!.defaultTemplateId!);
      if (template != null) {
        return template.structure.allQuestions.length;
      }
    }
    return structureService.getStructure().allQuestions.length;
  }

  /// Obtenir les statistiques par thème
  Future<Map<String, ThemeStats>> getStatsByTheme({
    required String userId,
    required String assessmentId,
  }) async {
    final assessment = await loadAssessment(
      userId: userId,
      assessmentId: assessmentId,
    );

    if (assessment == null) return {};

    final structure = _getStructureForAssessment(assessment);
    final stats = <String, ThemeStats>{};

    for (final theme in structure.sortedThemes) {
      final themeResponse = assessment.getThemeResponse(theme.id);
      final answeredCount = themeResponse?.responses.length ?? 0;
      final totalQuestions = theme.questions.length;
      final percentage = totalQuestions > 0 
          ? (answeredCount / totalQuestions) * 100 
          : 0.0;

      stats[theme.id] = ThemeStats(
        themeId: theme.id,
        themeTitle: theme.title,
        totalQuestions: totalQuestions,
        answeredCount: answeredCount,
        completionPercentage: percentage,
      );
    }

    return stats;
  }

  // ============================================
  // MÉTHODES UTILITAIRES
  // ============================================

  /// Obtenir les réponses sous forme de Map structurée
  Future<Map<String, Map<String, dynamic>>> getAssessmentSummary({
    required String userId,
    required String assessmentId,
  }) async {
    final assessment = await loadAssessment(
      userId: userId,
      assessmentId: assessmentId,
    );

    if (assessment == null) return {};

    final summary = <String, Map<String, dynamic>>{};

    final structure = _getStructureForAssessment(assessment);
    
    for (final themeResponse in assessment.themeResponses) {
      final themeId = themeResponse.themeId;
      final theme = structure.getTheme(themeId);
      
      if (theme != null) {
        final themeSummary = <String, dynamic>{};
        
        for (final questionResponse in themeResponse.responses) {
          final question = theme.getQuestion(questionResponse.questionId);
          if (question != null) {
            themeSummary[question.id] = {
              'text': question.text,
              'type': question.type.toJson(),
              'answer': questionResponse.answer.toJson(),
              'lastModified': questionResponse.lastModified.toIso8601String(),
            };
          }
        }
        
        summary[themeId] = {
          'themeTitle': theme.title,
          'questions': themeSummary,
        };
      }
    }

    return summary;
  }

  /// Mettre à jour le nom de l'IV pour un assessment
  Future<bool> updateIvName({
    required String userId,
    required String assessmentId,
    required String ivName,
  }) async {
    final assessment = await loadAssessment(
      userId: userId,
      assessmentId: assessmentId,
    );

    if (assessment == null) {
      return false;
    }

    final updatedAssessment = assessment.setIvName(ivName);
    await _saveAssessment(updatedAssessment);
    notifyListeners();

    return true;
  }
  
  /// Mettre à jour la date de l'assessment
  Future<bool> updateAssessmentDate({
    required String userId,
    required String assessmentId,
    required DateTime assessmentDate,
  }) async {
    final assessment = await loadAssessment(
      userId: userId,
      assessmentId: assessmentId,
    );

    if (assessment == null) {
      return false;
    }

    final updatedAssessment = assessment.setAssessmentDate(assessmentDate);
    await _saveAssessment(updatedAssessment);
    notifyListeners();

    return true;
  }

  /// Exporter les réponses d'un assessment en JSON
  Future<String?> exportAssessment({
    required String userId,
    required String assessmentId,
  }) async {
    final assessment = await loadAssessment(
      userId: userId,
      assessmentId: assessmentId,
    );

    if (assessment == null) return null;

    return json.encode(assessment.toJson());
  }

  /// Importer un assessment depuis JSON
  Future<UserAssessment?> importAssessment(String jsonString) async {
    try {
      final jsonData = jsonDecode(jsonString) as Map<String, dynamic>;
      final templateId = jsonData['templateId'] as String? ?? '';
      
      // Obtenir la structure appropriée
      AssessmentStructure? structure;
      if (_templateService != null && templateId.isNotEmpty) {
        final template = _templateService!.getTemplate(templateId);
        structure = template?.structure;
      }
      
      if (structure == null && _structureService != null) {
        structure = _structureService!.getStructure();
      }
      
      if (structure == null) {
        throw Exception('Aucune structure disponible pour importer l\'assessment');
      }
      
      final assessment = UserAssessment.fromJson(jsonData, structure);
      
      await _saveAssessment(assessment);
      notifyListeners();
      
      return assessment;
    } catch (e) {
      debugPrint('Erreur lors de l\'import: $e');
      return null;
    }
  }
}

/// Statistiques pour un thème
class ThemeStats {
  final String themeId;
  final String themeTitle;
  final int totalQuestions;
  final int answeredCount;
  final double completionPercentage;

  ThemeStats({
    required this.themeId,
    required this.themeTitle,
    required this.totalQuestions,
    required this.answeredCount,
    required this.completionPercentage,
  });
}
