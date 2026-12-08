import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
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

  /// Écritures exécutées l'une après l'autre : deux sauvegardes rapprochées
  /// ne s'entremêlent jamais.
  Future<void> _queue = Future<void>.value();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Box<Project> get _box => Hive.box<Project>(_boxName);

  /// Charge les projets. Les enregistrements des anciennes versions (clé
  /// numérique, sans identifiant ni date de création) sont réparés et
  /// ré-enregistrés sous leur identifiant : on écrit la nouvelle entrée avant
  /// de supprimer l'ancienne, donc une interruption ne perd rien.
  Future<void> _loadProjects() async {
    final seen = <String>{};
    final loaded = <Project>[];
    for (final entry in _box.toMap().entries) {
      var project = entry.value;
      var repaired = false;
      final id = project.id;
      if (id == null || id.isEmpty || !seen.add(id)) {
        project = project.copyWith(id: const Uuid().v4());
        seen.add(project.id!);
        repaired = true;
      }
      if (project.createdDate == null ||
          project.status == null ||
          project.priority == null) {
        project = project.copyWith(
          createdDate: project.createdDate ?? project.modifiedDate ?? DateTime.now(),
          status: project.status ?? ProjectStatus.draft,
          priority: project.priority ?? ProjectPriority.medium,
        );
        repaired = true;
      }
      if (repaired || entry.key != project.id) {
        await _box.put(project.id, project);
        if (entry.key != project.id) await _box.delete(entry.key);
      }
      loaded.add(project);
    }
    _projects = loaded..sort(_byCreationDesc);
  }

  static int _byCreationDesc(Project a, Project b) =>
      (b.createdDate ?? DateTime(0)).compareTo(a.createdDate ?? DateTime(0));

  /// Enregistre un seul projet, sous son identifiant.
  Future<void> _saveProject(Project project) => _serialized(() async {
    await _ensureBoxOpen();
    await _box.put(project.id, project);
  });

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
      statusHistory: [StatusChange(status: ProjectStatus.draft, date: DateTime.now())],
    );

    // Sauvegarder d'abord : la liste n'est modifiée qu'une fois l'écriture faite
    await _saveProject(project);
    _projects.insert(0, project);

    // Mettre à jour le dernier projet utilisé
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastProjectIdKey, project.id!);

    notifyListeners();

    return project;
  }

  /// Duplique un projet pour servir de modèle : même contenu (objectif,
  /// solution, chiffrage, planning), mais nouveau numéro d'identité, statut
  /// « brouillon », avancement remis à zéro, sans dossier, image ni document.
  Future<Project> duplicateProject(String projectId) async {
    final source = getProject(projectId);
    if (source == null) {
      throw Exception('Projet non trouvé: $projectId');
    }
    final json = Map<String, dynamic>.from(
      jsonDecode(jsonEncode(source.toJson())) as Map,
    );
    for (final key in const [
      'id',
      'folderPaths',
      'actualStartDate',
      'actualEndDate',
      'statusHistory',
      'createdDate',
      'modifiedDate',
    ]) {
      json.remove(key);
    }
    final identification = Map<String, dynamic>.from(
      json['identification'] as Map? ?? const {},
    )..remove('projectNumber');
    identification['affairName'] =
        '${source.affairName ?? 'Projet'} (copie)';
    json['identification'] = identification;
    for (final section in const ['siteSurvey', 'proposedSolution']) {
      final map = json[section];
      if (map is Map) {
        map['images'] = <dynamic>[];
        map['documents'] = <dynamic>[];
      }
    }
    final tasks = json['ganttTasks'];
    if (tasks is List) {
      for (final t in tasks) {
        if (t is Map) {
          t['status'] = TaskStatus.notStarted.toJsonString();
          t['completionPercentage'] = 0;
          t.remove('actualStartDate');
          t.remove('actualEndDate');
        }
      }
    }

    final now = DateTime.now();
    final copy = Project.fromJson(json).copyWith(
      id: const Uuid().v4(),
      status: ProjectStatus.draft,
      statusHistory: [StatusChange(status: ProjectStatus.draft, date: now)],
      createdDate: now,
      modifiedDate: now,
    );
    await _saveProject(copy);
    _projects.insert(0, copy);
    notifyListeners();
    return copy;
  }

  /// Met à jour un projet existant
  Future<Project> updateProject(Project project) async {
    final index = _projects.indexWhere((p) => p.id == project.id);

    if (project.id == null || index < 0) {
      throw Exception('Projet non trouvé: ${project.id}');
    }

    final now = DateTime.now();
    final previous = _projects[index];
    var saved = project.copyWith(modifiedDate: now);
    if (saved.status != null && saved.status != previous.status) {
      // Historique des statuts et dates réelles de début / fin
      final history = List<StatusChange>.from(
        project.statusHistory ?? previous.statusHistory ?? const <StatusChange>[],
      )..add(StatusChange(status: saved.status!, date: now));
      saved = saved.copyWith(
        statusHistory: history,
        actualStartDate: (saved.actualStartDate == null &&
                (saved.status == ProjectStatus.inProgress ||
                    saved.status == ProjectStatus.inImplementation))
            ? now
            : null,
        actualEndDate: (saved.actualEndDate == null &&
                saved.status == ProjectStatus.completed)
            ? now
            : null,
      );
    }
    await _saveProject(saved);
    _projects[index] = saved;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastProjectIdKey, saved.id!);

    notifyListeners();

    return saved;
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

    /// Champs à vider (`null` seul ne change rien) : objective, notes, tags,
    /// startDate, endDate, actualStartDate, actualEndDate.
    Set<String> clearFields = const {},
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
    
    if (clearFields.isEmpty) return await updateProject(updatedProject);

    // `copyWith` ne sait pas effacer une valeur : on repasse par le JSON.
    final json = updatedProject.toJson()
      ..removeWhere((key, _) => clearFields.contains(key));
    return await updateProject(Project.fromJson(json));
  }

  /// Supprime un projet.
  ///
  /// Les dossiers et fichiers du projet sur le disque sont **conservés**,
  /// sauf si [deleteFiles] est vrai.
  Future<bool> deleteProject(String projectId, {bool deleteFiles = false}) async {
    final index = _projects.indexWhere((p) => p.id == projectId);
    if (index < 0) return false;

    final project = _projects[index];
    await _serialized(() async {
      await _ensureBoxOpen();
      await _box.delete(projectId);
    });
    _projects.removeAt(index);

    if (deleteFiles) {
      await _fileStorageService.deleteProjectFolders(project);
    }

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_lastProjectIdKey) == projectId) {
      await prefs.remove(_lastProjectIdKey);
    }

    notifyListeners();
    return true;
  }

  /// Supprime tous les projets (les fichiers sur le disque sont conservés).
  Future<void> deleteAllProjects() async {
    await _serialized(() async {
      await _ensureBoxOpen();
      await _box.clear();
    });
    _projects.clear();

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

  /// Écrit sur le disque (dossier du projet) les images encore stockées en
  /// base64 dans la base, et ne garde dans la base que le chemin du fichier.
  /// Une image dont l'écriture échoue reste telle quelle dans la base.
  Future<Project> persistImagesToDisk(String projectId) async {
    final project = getProject(projectId);
    if (project == null) {
      throw Exception('Projet non trouvé: $projectId');
    }
    var changed = false;

    Future<List<ProjectImage>> convert(
      List<ProjectImage> images,
      String category,
    ) async {
      final out = <ProjectImage>[];
      for (final img in images) {
        final inline = (img.base64Data ?? '').isNotEmpty;
        if (!inline || (img.filePath ?? '').isNotEmpty) {
          out.add(img);
          continue;
        }
        try {
          final path = await _fileStorageService.saveProjectImage(
            project: project,
            image: img,
          );
          changed = true;
          out.add(ProjectImage(
            id: img.id,
            name: img.name,
            mimeType: img.mimeType,
            sizeBytes: img.sizeBytes,
            addedDate: img.addedDate,
            description: img.description,
            position: img.position,
            category: img.category ?? category,
            subfolder: img.subfolder,
            filePath: path,
          ));
        } catch (e) {
          debugPrint('Image conservée dans la base: $e');
          out.add(img);
        }
      }
      return out;
    }

    final site = project.siteSurvey;
    final solution = project.proposedSolution;
    final newSite = site == null
        ? null
        : site.copyWith(images: await convert(site.images, 'site'));
    final newSolution = solution == null
        ? null
        : solution.copyWith(images: await convert(solution.images, 'solution'));
    if (!changed) return project;
    return await updateProjectPartial(
      projectId: projectId,
      siteSurvey: newSite,
      proposedSolution: newSolution,
    );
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
      'completionPercentage': _projects.isEmpty
          ? 0.0
          : _projects.fold(0.0, (sum, p) => sum + p.completionPercentage) /
              _projects.length,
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

  /// Prépare un projet importé : identifiant unique (un projet déjà présent
  /// n'est jamais écrasé ni dupliqué avec le même identifiant).
  Project _prepareImported(Map<String, dynamic> json) {
    var project = Project.fromJson(json);
    final id = project.id;
    if (id == null || id.isEmpty || getProject(id) != null) {
      project = project.copyWith(id: const Uuid().v4());
    }
    return project.copyWith(
      createdDate: project.createdDate ?? DateTime.now(),
      status: project.status ?? ProjectStatus.draft,
      priority: project.priority ?? ProjectPriority.medium,
    );
  }

  /// Importe un projet depuis JSON
  Future<Project> importProject(String jsonString) async {
    final decoded = json.decode(jsonString);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Fichier de projet invalide');
    }
    final project = _prepareImported(decoded);
    await _saveProject(project);
    _projects.insert(0, project);
    _projects.sort(_byCreationDesc);
    notifyListeners();
    return project;
  }

  /// Importe plusieurs projets depuis JSON. Rien n'est ajouté si le fichier
  /// contient une entrée invalide.
  Future<int> importMultipleProjects(String jsonString) async {
    final decoded = json.decode(jsonString);
    if (decoded is! List || decoded.any((e) => e is! Map<String, dynamic>)) {
      throw const FormatException('Fichier de projets invalide');
    }
    final imported = <Project>[];
    for (final entry in decoded) {
      final project = _prepareImported(entry as Map<String, dynamic>);
      // Les identifiants du lot doivent aussi être distincts entre eux.
      final unique = imported.any((p) => p.id == project.id)
          ? project.copyWith(id: const Uuid().v4())
          : project;
      imported.add(unique);
    }
    for (final project in imported) {
      await _saveProject(project);
    }
    _projects
      ..insertAll(0, imported)
      ..sort(_byCreationDesc);
    notifyListeners();
    return imported.length;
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
