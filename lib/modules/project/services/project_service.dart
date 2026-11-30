import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/project.dart';
import '../models/project_identification.dart';
import '../models/site_survey.dart';
import '../models/proposed_solution.dart';
import '../models/pricing_proposal.dart';
import '../models/gantt_task.dart';
import '../models/project_image.dart';
import '../models/project_document.dart';
import 'project_adapters.dart';
import 'file_storage_service.dart';

/// Service pour gérer les projets
///
/// Ce service permet de:
/// - Créer, modifier, supprimer des projets
/// - Sauvegarder et charger les projets depuis Hive
/// - Rechercher et filtrer les projets
/// - Gérer l'état global des projets
class ProjectService extends ChangeNotifier {
  /// Nom de la box Hive pour les projets
  static const String _boxName = 'project_projects';

  /// Clé de stockage du dernier projet utilisé
  static const String _lastProjectIdKey = 'project_last_project_id';

  /// Liste des projets
  List<Project> _projects = [];

  /// Indique si le chargement est en cours
  bool _isLoading = false;

  /// Dernière erreur rencontrée
  String? _error;

  /// Instance du service de stockage de fichiers
  final FileStorageService _fileStorageService = FileStorageService();

  /// Initialisation du service
  Future<void> init() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Enregistrer les adaptateurs Hive
      registerProjectAdapters();

      // Ouvrir la box Hive
      await _ensureBoxOpen();

      // Charger les projets
      await _loadProjects();

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _error = 'Erreur lors de l\'initialisation: ${e.toString()}';
      notifyListeners();
      debugPrint('ProjectService init error: $e');
      rethrow;
    }
  }

  /// Vérifie que la box est ouverte
  Future<void> _ensureBoxOpen() async {
    if (!Hive.isBoxOpen(_boxName)) {
      await Hive.openBox<Project>(_boxName);
    }
  }

  /// Charge tous les projets depuis Hive
  Future<void> _loadProjects() async {
    final box = Hive.box<Project>(_boxName);
    final projectList = box.values.toList();
    
    // Trier par date de création (plus récent en premier)
    _projects = projectList
      ..sort((a, b) => (b.createdDate ?? DateTime(0)).compareTo(a.createdDate ?? DateTime(0)));
  }

  /// Sauvegarde tous les projets dans Hive
  Future<void> _saveProjects() async {
    await _ensureBoxOpen();
    final box = Hive.box<Project>(_boxName);
    
    // Effacer et réécrire tous les projets
    await box.clear();
    
    for (final project in _projects) {
      await box.add(project);
    }
  }

  /// Sauvegarde un projet individuellement
  Future<void> _saveProject(Project project) async {
    await _ensureBoxOpen();
    final box = Hive.box<Project>(_boxName);
    
    // Trouver et remplacer le projet existant
    final index = _projects.indexWhere((p) => p.id == project.id);
    if (index >= 0) {
      await box.putAt(index, project);
    } else {
      await box.add(project);
    }
  }

  // ============================================
  // GETTERS
  // ============================================

  /// Obtient tous les projets
  List<Project> get projects => List.unmodifiable(_projects);

  /// Indique si le chargement est en cours
  bool get isLoading => _isLoading;

  /// Dernière erreur rencontrée
  String? get error => _error;

  /// Vérifie si les projets sont chargés
  bool get isLoaded => !_isLoading && _error == null;

  /// Nombre total de projets
  int get projectCount => _projects.length;

  /// Obtient un projet par son ID
  Project? getProject(String projectId) {
    try {
      return _projects.firstWhere((p) => p.id == projectId);
    } catch (_) {
      return null;
    }
  }

  /// Obtient le dernier projet créé
  Project? get lastProject {
    if (_projects.isEmpty) return null;
    return _projects.first;
  }

  /// Obtient le dernier projet utilisé (stocké dans SharedPreferences)
  Future<Project?> getLastUsedProject() async {
    final prefs = await SharedPreferences.getInstance();
    final lastProjectId = prefs.getString(_lastProjectIdKey);
    
    if (lastProjectId != null) {
      return getProject(lastProjectId);
    }
    return lastProject;
  }

  // ============================================
  // CRUD OPERATIONS
  // ============================================

  /// Crée un nouveau projet
  Future<Project> createProject({
    required String iv,
    required String client,
    required String affairName,
    String objective = '',
    String? projectNumber,
    String? clientReference,
    String? createdBy,
  }) async {
    // Créer l'identification
    final identification = ProjectIdentification(
      iv: iv,
      client: client,
      affairName: affairName,
      projectNumber: projectNumber,
      clientReference: clientReference,
    );

    // Créer le projet
    final project = Project.empty(
      iv: iv,
      client: client,
      affairName: affairName,
      createdBy: createdBy,
    ).copyWith(
      identification: identification,
      objective: objective,
    );

    // Ajouter à la liste
    _projects.insert(0, project);
    
    // Sauvegarder
    await _saveProjects();
    
    // Mettre à jour le dernier projet utilisé
    final prefs = await SharedPreferences.getInstance();
    if (project.id != null) {
      await prefs.setString(_lastProjectIdKey, project.id!);
    }
    
    notifyListeners();
    
    return project;
  }

  /// Met à jour un projet existant
  Future<Project> updateProject(Project project) async {
    final index = _projects.indexWhere((p) => p.id == project.id);
    
    if (index < 0) {
      throw Exception('Projet non trouvé: ${project.id}');
    }
    
    // Mettre à jour le projet dans la liste
    _projects[index] = project;
    
    // Sauvegarder
    await _saveProject(project);
    
    // Mettre à jour le dernier projet utilisé
    final prefs = await SharedPreferences.getInstance();
    if (project.id != null) {
      await prefs.setString(_lastProjectIdKey, project.id!);
    }
    
    notifyListeners();
    
    return project;
  }

  /// Met à jour partiellement un projet
  Future<Project> updateProjectPartial({
    required String projectId,
    ProjectIdentification? identification,
    String? objective,
    SiteSurvey? siteSurvey,
    ProposedSolution? proposedSolution,
    PricingProposal? pricingProposal,
    List<GanttTask>? ganttTasks,
    ProjectStatus? status,
    ProjectPriority? priority,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? actualStartDate,
    DateTime? actualEndDate,
    String? notes,
    List<String>? tags,
  }) async {
    final project = getProject(projectId);
    
    if (project == null) {
      throw Exception('Projet non trouvé: $projectId');
    }
    
    final updatedProject = project.copyWith(
      identification: identification,
      objective: objective,
      siteSurvey: siteSurvey,
      proposedSolution: proposedSolution,
      pricingProposal: pricingProposal,
      ganttTasks: ganttTasks,
      status: status,
      priority: priority,
      startDate: startDate,
      endDate: endDate,
      actualStartDate: actualStartDate,
      actualEndDate: actualEndDate,
      notes: notes,
      tags: tags,
      modifiedDate: DateTime.now(),
    );
    
    return await updateProject(updatedProject);
  }

  /// Supprime un projet
  Future<bool> deleteProject(String projectId) async {
    final index = _projects.indexWhere((p) => p.id == projectId);
    
    if (index < 0) {
      return false;
    }
    
    // Supprimer le dossier du projet
    final project = _projects[index];
    await _fileStorageService.deleteProjectFolders(project);
    
    // Supprimer de la liste
    _projects.removeAt(index);
    
    // Sauvegarder
    await _saveProjects();
    
    // Si c'était le dernier projet utilisé, le supprimer
    final prefs = await SharedPreferences.getInstance();
    final lastProjectId = prefs.getString(_lastProjectIdKey);
    if (lastProjectId == projectId) {
      await prefs.remove(_lastProjectIdKey);
    }
    
    notifyListeners();
    
    return true;
  }

  /// Supprime tous les projets
  Future<void> deleteAllProjects() async {
    // Supprimer tous les dossiers
    for (final project in _projects) {
      await _fileStorageService.deleteProjectFolders(project);
    }
    
    // Vider la liste
    _projects.clear();
    
    // Sauvegarder
    await _saveProjects();
    
    // Supprimer le dernier projet utilisé
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_lastProjectIdKey);
    
    notifyListeners();
  }

  // ============================================
  // PROJET ET DOSSIERS
  // ============================================

  /// Crée les dossiers du projet avec l'architecture standard
  Future<Project> createProjectFolders({
    required String projectId,
    String? basePath,
  }) async {
    final project = getProject(projectId);
    
    if (project == null) {
      throw Exception('Projet non trouvé: $projectId');
    }
    
    // Créer les dossiers avec l'architecture standard
    final folderPaths = await _fileStorageService.createProjectFolderStructure(
      project: project,
      basePath: basePath,
    );
    
    // Mettre à jour le projet avec les chemins des dossiers
    final updatedProject = project.copyWith(
      folderPaths: folderPaths,
      modifiedDate: DateTime.now(),
    );
    
    return await updateProject(updatedProject);
  }

  /// Ouvre le dossier du projet dans l'explorateur de fichiers
  Future<bool> openProjectFolder(String projectId) async {
    final project = getProject(projectId);
    
    if (project == null) {
      return false;
    }
    
    return await _fileStorageService.openProjectFolder(project);
  }

  // ============================================
  // RECHERCHE ET FILTRES
  // ============================================

  /// Recherche des projets par texte
  List<Project> searchProjects(String query) {
    if (query.isEmpty) {
      return projects;
    }
    
    final lowerQuery = query.toLowerCase();
    
    return _projects.where((project) {
      final iv = project.identification.iv?.toLowerCase();
      final client = project.identification.client?.toLowerCase();
      final affairName = project.identification.affairName?.toLowerCase();
      final objective = project.objective?.toLowerCase();
      final projectNumber = project.identification.projectNumber?.toLowerCase();
      final tags = project.tags;
      
      return (iv != null && iv.contains(lowerQuery)) ||
          (client != null && client.contains(lowerQuery)) ||
          (affairName != null && affairName.contains(lowerQuery)) ||
          (objective != null && objective.contains(lowerQuery)) ||
          (projectNumber != null && projectNumber.contains(lowerQuery)) ||
          (tags != null && tags.any((tag) => tag.toLowerCase().contains(lowerQuery)));
    }).toList();
  }

  /// Filtre les projets par statut
  List<Project> filterByStatus(ProjectStatus? status) {
    if (status == null) {
      return projects;
    }
    
    return _projects.where((project) => project.status == status).toList();
  }

  /// Filtre les projets par priorité
  List<Project> filterByPriority(ProjectPriority? priority) {
    if (priority == null) {
      return projects;
    }
    
    return _projects.where((project) => project.priority == priority).toList();
  }

  /// Filtre les projets par IV
  List<Project> filterByIV(String? iv) {
    if (iv == null || iv.isEmpty) {
      return projects;
    }
    
    return _projects.where((project) => project.identification.iv == iv).toList();
  }

  /// Filtre les projets par client
  List<Project> filterByClient(String? client) {
    if (client == null || client.isEmpty) {
      return projects;
    }
    
    return _projects.where((project) => project.identification.client == client).toList();
  }

  /// Filtre les projets par date de création
  List<Project> filterByDateRange(DateTime? startDate, DateTime? endDate) {
    return _projects.where((project) {
      if (startDate != null && project.createdDate != null && project.createdDate!.isBefore(startDate)) {
        return false;
      }
      if (endDate != null && project.createdDate != null && project.createdDate!.isAfter(endDate)) {
        return false;
      }
      return true;
    }).toList();
  }

  /// Obtient les projets récents (créés dans les X derniers jours)
  List<Project> getRecentProjects({int days = 30}) {
    final cutoffDate = DateTime.now().subtract(Duration(days: days));
    return _projects.where((project) => project.createdDate != null && project.createdDate!.isAfter(cutoffDate)).toList();
  }

  // ============================================
  // STATISTIQUES
  // ============================================

  /// Obtient les statistiques des projets
  Map<String, dynamic> getStatistics() {
    final byStatus = <ProjectStatus, int>{};
    final byPriority = <ProjectPriority, int>{};
    
    for (final status in ProjectStatus.values) {
      byStatus[status] = 0;
    }
    
    for (final priority in ProjectPriority.values) {
      byPriority[priority] = 0;
    }
    
    for (final project in _projects) {
      if (project.status != null) {
        byStatus[project.status!] = (byStatus[project.status!] ?? 0) + 1;
      }
      if (project.priority != null) {
        byPriority[project.priority!] = (byPriority[project.priority!] ?? 0) + 1;
      }
    }
    
    final totalImages = _projects.fold(0, (sum, p) => sum + p.totalImages);
    final totalDocuments = _projects.fold(0, (sum, p) => sum + p.totalDocuments);
    
    return {
      'total': _projects.length,
      'byStatus': byStatus,
      'byPriority': byPriority,
      'totalImages': totalImages,
      'totalDocuments': totalDocuments,
      'completionPercentage': _projects.fold(0.0, (sum, p) => sum + p.completionPercentage) / _projects.length,
    };
  }

  // ============================================
  // EXPORT/IMPORT
  // ============================================

  /// Exporte un projet en JSON
  String exportProject(String projectId) {
    final project = getProject(projectId);
    if (project == null) {
      throw Exception('Projet non trouvé: $projectId');
    }
    return json.encode(project.toJson());
  }

  /// Exporte tous les projets en JSON
  String exportAllProjects() {
    return json.encode(_projects.map((p) => p.toJson()).toList());
  }

  /// Importe un projet depuis JSON
  Future<Project> importProject(String jsonString) async {
    final projectJson = json.decode(jsonString) as Map<String, dynamic>;
    final project = Project.fromJson(projectJson);
    
    // Ajouter à la liste
    _projects.insert(0, project);
    
    // Sauvegarder
    await _saveProjects();
    
    notifyListeners();
    
    return project;
  }

  /// Importe plusieurs projets depuis JSON
  Future<int> importMultipleProjects(String jsonString) async {
    final projectsJson = json.decode(jsonString) as List;
    final newProjects = projectsJson
        .map((pj) => Project.fromJson(pj as Map<String, dynamic>))
        .toList();
    
    // Ajouter à la liste (au début)
    _projects.insertAll(0, newProjects);
    
    // Sauvegarder
    await _saveProjects();
    
    notifyListeners();
    
    return newProjects.length;
  }

  // ============================================
  // GESTION DES IMAGES
  // ============================================

  /// Ajoute une image à l'état des lieux d'un projet
  Future<Project> addSiteSurveyImage({
    required String projectId,
    required ProjectImage image,
  }) async {
    final project = getProject(projectId);
    if (project == null) {
      throw Exception('Projet non trouvé: $projectId');
    }
    
    if (project.siteSurvey == null) {
      throw Exception('SiteSurvey est null pour le projet: $projectId');
    }
    final updatedSiteSurvey = project.siteSurvey!.addImage(image);
    
    return await updateProjectPartial(
      projectId: projectId,
      siteSurvey: updatedSiteSurvey,
    );
  }

  /// Ajoute une image à la solution proposée d'un projet
  Future<Project> addProposedSolutionImage({
    required String projectId,
    required ProjectImage image,
  }) async {
    final project = getProject(projectId);
    if (project == null) {
      throw Exception('Projet non trouvé: $projectId');
    }
    
    if (project.proposedSolution == null) {
      throw Exception('ProposedSolution est null pour le projet: $projectId');
    }
    final updatedProposedSolution = project.proposedSolution!.addImage(image);
    
    return await updateProjectPartial(
      projectId: projectId,
      proposedSolution: updatedProposedSolution,
    );
  }

  /// Supprime une image de l'état des lieux
  Future<Project> removeSiteSurveyImage({
    required String projectId,
    required String imageId,
  }) async {
    final project = getProject(projectId);
    if (project == null) {
      throw Exception('Projet non trouvé: $projectId');
    }
    
    if (project.siteSurvey == null) {
      throw Exception('SiteSurvey est null pour le projet: $projectId');
    }
    final updatedSiteSurvey = project.siteSurvey!.removeImage(imageId);
    
    return await updateProjectPartial(
      projectId: projectId,
      siteSurvey: updatedSiteSurvey,
    );
  }

  /// Supprime une image de la solution proposée
  Future<Project> removeProposedSolutionImage({
    required String projectId,
    required String imageId,
  }) async {
    final project = getProject(projectId);
    if (project == null) {
      throw Exception('Projet non trouvé: $projectId');
    }
    
    if (project.proposedSolution == null) {
      throw Exception('ProposedSolution est null pour le projet: $projectId');
    }
    final updatedProposedSolution = project.proposedSolution!.removeImage(imageId);
    
    return await updateProjectPartial(
      projectId: projectId,
      proposedSolution: updatedProposedSolution,
    );
  }

  // ============================================
  // GESTION DES DOCUMENTS
  // ============================================

  /// Ajoute un document à l'état des lieux
  Future<Project> addSiteSurveyDocument({
    required String projectId,
    required ProjectDocument document,
  }) async {
    final project = getProject(projectId);
    if (project == null) {
      throw Exception('Projet non trouvé: $projectId');
    }
    
    if (project.siteSurvey == null) {
      throw Exception('SiteSurvey est null pour le projet: $projectId');
    }
    final updatedSiteSurvey = project.siteSurvey!.addDocument(document);
    
    return await updateProjectPartial(
      projectId: projectId,
      siteSurvey: updatedSiteSurvey,
    );
  }

  /// Ajoute un document à la solution proposée
  Future<Project> addProposedSolutionDocument({
    required String projectId,
    required ProjectDocument document,
  }) async {
    final project = getProject(projectId);
    if (project == null) {
      throw Exception('Projet non trouvé: $projectId');
    }
    
    if (project.proposedSolution == null) {
      throw Exception('ProposedSolution est null pour le projet: $projectId');
    }
    final updatedProposedSolution = project.proposedSolution!.addDocument(document);
    
    return await updateProjectPartial(
      projectId: projectId,
      proposedSolution: updatedProposedSolution,
    );
  }

  /// Supprime un document de l'état des lieux
  Future<Project> removeSiteSurveyDocument({
    required String projectId,
    required String documentId,
  }) async {
    final project = getProject(projectId);
    if (project == null) {
      throw Exception('Projet non trouvé: $projectId');
    }
    
    if (project.siteSurvey == null) {
      throw Exception('SiteSurvey est null pour le projet: $projectId');
    }
    final updatedSiteSurvey = project.siteSurvey!.removeDocument(documentId);
    
    return await updateProjectPartial(
      projectId: projectId,
      siteSurvey: updatedSiteSurvey,
    );
  }

  /// Supprime un document de la solution proposée
  Future<Project> removeProposedSolutionDocument({
    required String projectId,
    required String documentId,
  }) async {
    final project = getProject(projectId);
    if (project == null) {
      throw Exception('Projet non trouvé: $projectId');
    }
    
    if (project.proposedSolution == null) {
      throw Exception('ProposedSolution est null pour le projet: $projectId');
    }
    final updatedProposedSolution = project.proposedSolution!.removeDocument(documentId);
    
    return await updateProjectPartial(
      projectId: projectId,
      proposedSolution: updatedProposedSolution,
    );
  }

  @override
  String toString() => 'ProjectService($_projects.length projets)';
}
