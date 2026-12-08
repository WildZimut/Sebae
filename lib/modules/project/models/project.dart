import 'package:equatable/equatable.dart';
import 'package:uuid/uuid.dart';
import 'project_identification.dart';
import 'site_survey.dart';
import 'proposed_solution.dart';
import 'pricing_proposal.dart';
import 'gantt_task.dart';
import 'project_image.dart';
import 'project_document.dart';

/// Statut d'un projet
enum ProjectStatus {
  draft,           // Brouillon
  inProgress,      // En cours
  waitingForValidation, // En attente de validation
  validated,       // Validé
  inImplementation, // En implémentation
  completed,       // Terminé
  cancelled,       // Annulé
  archived,        // Archivé
}

/// Changement de statut horodaté (historique du projet)
class StatusChange extends Equatable {
  final ProjectStatus status;
  final DateTime date;

  const StatusChange({required this.status, required this.date});

  @override
  List<Object?> get props => [status, date];

  factory StatusChange.fromJson(Map<String, dynamic> json) => StatusChange(
    status: ProjectStatusExtension.fromJsonString(
      json['status'] as String? ?? 'draft',
    ),
    date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
  );

  Map<String, dynamic> toJson() => {
    'status': status.toJsonString(),
    'date': date.toIso8601String(),
  };
}

/// Extension pour ProjectStatus
extension ProjectStatusExtension on ProjectStatus {
  /// Obtient le nom du statut
  String get name {
    switch (this) {
      case ProjectStatus.draft:
        return 'Brouillon';
      case ProjectStatus.inProgress:
        return 'En cours';
      case ProjectStatus.waitingForValidation:
        return 'En attente de validation';
      case ProjectStatus.validated:
        return 'Validé';
      case ProjectStatus.inImplementation:
        return 'En implémentation';
      case ProjectStatus.completed:
        return 'Terminé';
      case ProjectStatus.cancelled:
        return 'Annulé';
      case ProjectStatus.archived:
        return 'Archivé';
    }
  }

  /// Obtient la couleur associée
  int get colorValue {
    switch (this) {
      case ProjectStatus.draft:
        return 0xFF9E9E9E; // Gris
      case ProjectStatus.inProgress:
        return 0xFF2196F3; // Bleu
      case ProjectStatus.waitingForValidation:
        return 0xFFFF9800; // Orange
      case ProjectStatus.validated:
        return 0xFF4CAF50; // Vert
      case ProjectStatus.inImplementation:
        return 0xFF009688; // Teal
      case ProjectStatus.completed:
        return 0xFF8BC34A; // Vert clair
      case ProjectStatus.cancelled:
        return 0xFFF44336; // Rouge
      case ProjectStatus.archived:
        return 0xFF607D8B; // Bleu gris
    }
  }

  /// Convertit en JSON
  String toJsonString() {
    return toString().split('.').last;
  }

  /// Crée depuis JSON
  static ProjectStatus fromJsonString(String value) {
    switch (value) {
      case 'draft':
        return ProjectStatus.draft;
      case 'inProgress':
        return ProjectStatus.inProgress;
      case 'waitingForValidation':
        return ProjectStatus.waitingForValidation;
      case 'validated':
        return ProjectStatus.validated;
      case 'inImplementation':
        return ProjectStatus.inImplementation;
      case 'completed':
        return ProjectStatus.completed;
      case 'cancelled':
        return ProjectStatus.cancelled;
      case 'archived':
        return ProjectStatus.archived;
      default:
        return ProjectStatus.draft;
    }
  }
}

/// Priorité d'un projet
enum ProjectPriority {
  low,
  medium,
  high,
  critical,
}

/// Extension pour ProjectPriority
extension ProjectPriorityExtension on ProjectPriority {
  /// Obtient le nom
  String get name {
    switch (this) {
      case ProjectPriority.low:
        return 'Faible';
      case ProjectPriority.medium:
        return 'Moyenne';
      case ProjectPriority.high:
        return 'Élevée';
      case ProjectPriority.critical:
        return 'Critique';
    }
  }

  /// Obtient la couleur
  int get colorValue {
    switch (this) {
      case ProjectPriority.low:
        return 0xFF4CAF50; // Vert
      case ProjectPriority.medium:
        return 0xFFFF9800; // Orange
      case ProjectPriority.high:
        return 0xFFF44336; // Rouge
      case ProjectPriority.critical:
        return 0xFF9C27B0; // Violet
    }
  }

  /// Convertit en JSON
  String toJsonString() {
    return toString().split('.').last;
  }

  /// Crée depuis JSON
  static ProjectPriority fromJsonString(String value) {
    switch (value) {
      case 'low':
        return ProjectPriority.low;
      case 'medium':
        return ProjectPriority.medium;
      case 'high':
        return ProjectPriority.high;
      case 'critical':
        return ProjectPriority.critical;
      default:
        return ProjectPriority.medium;
    }
  }
}

/// Modèle principal d'un projet
class Project extends Equatable {
  /// ID unique du projet
  final String? id;

  /// Identification du projet
  final ProjectIdentification identification;

  /// Objectif du projet
  final String? objective;

  /// État des lieux de la solution en place
  final SiteSurvey? siteSurvey;

  /// Solution proposée
  final ProposedSolution? proposedSolution;

  /// Proposition tarifaire et planning
  final PricingProposal? pricingProposal;

  /// Diagramme de GANTT (liste des tâches)
  final List<GanttTask>? ganttTasks;

  /// Statut du projet
  final ProjectStatus? status;

  /// Priorité du projet
  final ProjectPriority? priority;

  /// Date de début prévue
  final DateTime? startDate;

  /// Date de fin prévue
  final DateTime? endDate;

  /// Date de début réelle
  final DateTime? actualStartDate;

  /// Date de fin réelle
  final DateTime? actualEndDate;

  /// Date de création du projet
  final DateTime? createdDate;

  /// Date de dernière modification
  final DateTime? modifiedDate;

  /// Chemins des dossiers créés (pour chaque sous-dossier de l'architecture)
  final Map<String, String>? folderPaths;

  /// Notes supplémentaires
  final String? notes;

  /// Tags/Catégories
  final List<String>? tags;

  /// Créé par (ID utilisateur)
  final String? createdBy;

  /// Historique des changements de statut
  final List<StatusChange>? statusHistory;

  const Project({
    this.id,
    required this.identification,
    this.objective,
    this.siteSurvey,
    this.proposedSolution,
    this.pricingProposal,
    this.ganttTasks,
    this.status,
    this.priority,
    this.startDate,
    this.endDate,
    this.actualStartDate,
    this.actualEndDate,
    this.createdDate,
    this.modifiedDate,
    this.folderPaths,
    this.notes,
    this.tags,
    this.createdBy,
    this.statusHistory,
  });

  @override
  List<Object?> get props => [
    id,
    identification,
    objective,
    siteSurvey,
    proposedSolution,
    pricingProposal,
    ganttTasks,
    status,
    priority,
    startDate,
    endDate,
    actualStartDate,
    actualEndDate,
    createdDate,
    modifiedDate,
    folderPaths,
    notes,
    tags,
    createdBy,
    statusHistory,
  ];

  /// Crée un projet à partir d'un JSON
  factory Project.fromJson(Map<String, dynamic> json) {
    final folderPathsJson = json['folderPaths'] as Map<String, dynamic>? ?? {};

    return Project(
      id: json['id'] as String?,
      identification: ProjectIdentification.fromJson(
        json['identification'] as Map<String, dynamic>? ?? {},
      ),
      objective: json['objective'] as String? ?? '',
      siteSurvey: SiteSurvey.fromJson(
        json['siteSurvey'] as Map<String, dynamic>? ?? {},
      ),
      proposedSolution: ProposedSolution.fromJson(
        json['proposedSolution'] as Map<String, dynamic>? ?? {},
      ),
      pricingProposal: PricingProposal.fromJson(
        json['pricingProposal'] as Map<String, dynamic>? ?? {},
      ),
      ganttTasks: (json['ganttTasks'] as List? ?? [])
          .map((task) => GanttTask.fromJson(task as Map<String, dynamic>))
          .toList(),
      status: ProjectStatusExtension.fromJsonString(
        json['status'] as String? ?? 'draft',
      ),
      priority: ProjectPriorityExtension.fromJsonString(
        json['priority'] as String? ?? 'medium',
      ),
      startDate: json['startDate'] != null
          ? DateTime.parse(json['startDate'] as String)
          : null,
      endDate: json['endDate'] != null
          ? DateTime.parse(json['endDate'] as String)
          : null,
      actualStartDate: json['actualStartDate'] != null
          ? DateTime.parse(json['actualStartDate'] as String)
          : null,
      actualEndDate: json['actualEndDate'] != null
          ? DateTime.parse(json['actualEndDate'] as String)
          : null,
      createdDate: json['createdDate'] != null
          ? DateTime.parse(json['createdDate'] as String)
          : null,
      modifiedDate: json['modifiedDate'] != null
          ? DateTime.parse(json['modifiedDate'] as String)
          : null,
      folderPaths: folderPathsJson.map(
        (key, value) => MapEntry(key, value as String),
      ),
      notes: json['notes'] as String?,
      tags: List<String>.from(json['tags'] as List? ?? []),
      createdBy: json['createdBy'] as String?,
      statusHistory: (json['statusHistory'] as List? ?? [])
          .map((e) => StatusChange.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  /// Convertit en JSON
  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'identification': identification.toJson(),
      if (objective != null) 'objective': objective,
      if (siteSurvey != null) 'siteSurvey': siteSurvey!.toJson(),
      if (proposedSolution != null) 'proposedSolution': proposedSolution!.toJson(),
      if (pricingProposal != null) 'pricingProposal': pricingProposal!.toJson(),
      if (ganttTasks != null) 'ganttTasks': ganttTasks!.map((task) => task.toJson()).toList(),
      if (status != null) 'status': status!.toJsonString(),
      if (priority != null) 'priority': priority!.toJsonString(),
      if (startDate != null) 'startDate': startDate!.toIso8601String(),
      if (endDate != null) 'endDate': endDate!.toIso8601String(),
      if (actualStartDate != null) 'actualStartDate': actualStartDate!.toIso8601String(),
      if (actualEndDate != null) 'actualEndDate': actualEndDate!.toIso8601String(),
      if (createdDate != null) 'createdDate': createdDate!.toIso8601String(),
      if (modifiedDate != null) 'modifiedDate': modifiedDate!.toIso8601String(),
      if (folderPaths != null) 'folderPaths': folderPaths,
      if (notes != null) 'notes': notes,
      if (tags != null) 'tags': tags,
      if (createdBy != null) 'createdBy': createdBy,
      if (statusHistory != null)
        'statusHistory': statusHistory!.map((e) => e.toJson()).toList(),
    };
  }

  /// Crée une copie avec des modifications
  Project copyWith({
    String? id,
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
    DateTime? createdDate,
    DateTime? modifiedDate,
    Map<String, String>? folderPaths,
    String? notes,
    List<String>? tags,
    String? createdBy,
    List<StatusChange>? statusHistory,
  }) {
    return Project(
      id: id ?? this.id,
      identification: identification ?? this.identification,
      objective: objective ?? this.objective,
      siteSurvey: siteSurvey ?? this.siteSurvey,
      proposedSolution: proposedSolution ?? this.proposedSolution,
      pricingProposal: pricingProposal ?? this.pricingProposal,
      ganttTasks: ganttTasks ?? this.ganttTasks,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      actualStartDate: actualStartDate ?? this.actualStartDate,
      actualEndDate: actualEndDate ?? this.actualEndDate,
      createdDate: createdDate ?? this.createdDate,
      modifiedDate: modifiedDate ?? this.modifiedDate,
      folderPaths: folderPaths ?? this.folderPaths,
      notes: notes ?? this.notes,
      tags: tags ?? this.tags,
      createdBy: createdBy ?? this.createdBy,
      statusHistory: statusHistory ?? this.statusHistory,
    );
  }

  /// Crée un projet vide avec identification minimale
  factory Project.empty({
    required String iv,
    required String client,
    required String affairName,
    String? createdBy,
  }) {
    final now = DateTime.now();
    return Project(
      id: const Uuid().v4(),
      identification: ProjectIdentification(
        iv: iv,
        client: client,
        affairName: affairName,
      ),
      status: ProjectStatus.draft,
      priority: ProjectPriority.medium,
      createdDate: now,
      modifiedDate: now,
      createdBy: createdBy,
    );
  }

  /// Mettre à jour l'identification
  Project updateIdentification(ProjectIdentification newIdentification) {
    return copyWith(
      identification: newIdentification,
      modifiedDate: DateTime.now(),
    );
  }

  /// Mettre à jour l'objectif
  Project updateObjective(String newObjective) {
    return copyWith(
      objective: newObjective,
      modifiedDate: DateTime.now(),
    );
  }

  /// Mettre à jour l'état des lieux
  Project updateSiteSurvey(SiteSurvey newSiteSurvey) {
    return copyWith(
      siteSurvey: newSiteSurvey,
      modifiedDate: DateTime.now(),
    );
  }

  /// Mettre à jour la solution proposée
  Project updateProposedSolution(ProposedSolution newProposedSolution) {
    return copyWith(
      proposedSolution: newProposedSolution,
      modifiedDate: DateTime.now(),
    );
  }

  /// Mettre à jour la proposition tarifaire
  Project updatePricingProposal(PricingProposal newPricingProposal) {
    return copyWith(
      pricingProposal: newPricingProposal,
      modifiedDate: DateTime.now(),
    );
  }

  /// Ajouter une tâche GANTT
  Project addGanttTask(GanttTask task) {
    final newTasks = List<GanttTask>.from(ganttTasks ?? [])..add(task);
    return copyWith(
      ganttTasks: newTasks,
      modifiedDate: DateTime.now(),
    );
  }

  /// Supprimer une tâche GANTT par ID
  Project removeGanttTask(String taskId) {
    final newTasks = (ganttTasks ?? []).where((task) => task.id != taskId).toList();
    return copyWith(
      ganttTasks: newTasks,
      modifiedDate: DateTime.now(),
    );
  }

  /// Mettre à jour une tâche GANTT
  Project updateGanttTask(GanttTask updatedTask) {
    final index = (ganttTasks ?? []).indexWhere((task) => task.id == updatedTask.id);
    if (index >= 0) {
      final newTasks = List<GanttTask>.from(ganttTasks ?? []);
      newTasks[index] = updatedTask;
      return copyWith(
        ganttTasks: newTasks,
        modifiedDate: DateTime.now(),
      );
    }
    return this;
  }

  /// Mettre à jour le statut
  Project updateStatus(ProjectStatus newStatus) {
    return copyWith(
      status: newStatus,
      modifiedDate: DateTime.now(),
    );
  }

  /// Mettre à jour la priorité
  Project updatePriority(ProjectPriority newPriority) {
    return copyWith(
      priority: newPriority,
      modifiedDate: DateTime.now(),
    );
  }

  /// Ajouter un chemin de dossier
  Project addFolderPath(String folderName, String path) {
    final newPaths = Map<String, String>.from(folderPaths ?? {});
    newPaths[folderName] = path;
    return copyWith(
      folderPaths: newPaths,
      modifiedDate: DateTime.now(),
    );
  }

  /// Ajouter un tag
  Project addTag(String tag) {
    if (!((tags ?? []).contains(tag))) {
      final newTags = List<String>.from(tags ?? [])..add(tag);
      return copyWith(
        tags: newTags,
        modifiedDate: DateTime.now(),
      );
    }
    return this;
  }

  /// Supprimer un tag
  Project removeTag(String tag) {
    final newTags = (tags ?? []).where((t) => t != tag).toList();
    return copyWith(
      tags: newTags,
      modifiedDate: DateTime.now(),
    );
  }

  /// Vérifie si le projet est complet (toutes les sections principales remplies)
  bool get isComplete {
    return identification.isComplete &&
        ((objective?.isNotEmpty ?? false) || (siteSurvey?.isComplete ?? false) || (proposedSolution?.isComplete ?? false));
  }

  /// Vérifie si le projet a des données d'état des lieux
  bool get hasSiteSurvey => siteSurvey?.isComplete ?? false;

  /// Vérifie si le projet a une solution proposée
  bool get hasProposedSolution => proposedSolution?.isComplete ?? false;

  /// Vérifie si le projet a une proposition tarifaire
  bool get hasPricingProposal => pricingProposal?.isEmpty == false;

  /// Vérifie si le projet a des tâches GANTT
  bool get hasGanttTasks => (ganttTasks?.isNotEmpty ?? false);

  /// Obtient le nom du projet pour affichage
  String? get displayName => identification.displayName;

  /// Obtient le nom du client
  String? get clientName => identification.client;

  /// Obtient le nom de l'IV
  String? get ivName => identification.iv;

  /// Obtient le nom de l'affaire
  String? get affairName => identification.affairName;

  /// Obtient la durée prévue en jours
  int? get plannedDurationDays {
    if (startDate == null || endDate == null) return null;
    return endDate!.difference(startDate!).inDays + 1;
  }

  /// Obtient la durée réelle en jours
  int? get actualDurationDays {
    if (actualStartDate == null || actualEndDate == null) return null;
    return actualEndDate!.difference(actualStartDate!).inDays + 1;
  }

  /// Obtient le coût total de la proposition tarifaire
  double? get totalProposalAmount => pricingProposal?.totalIncludingVat;

  /// Obtient le nombre total d'images dans le projet
  int get totalImages {
    return (siteSurvey?.images.length ?? 0) + (proposedSolution?.images.length ?? 0);
  }

  /// Obtient le nombre total de documents dans le projet
  int get totalDocuments {
    return (siteSurvey?.documents.length ?? 0) + (proposedSolution?.documents.length ?? 0);
  }

  /// Obtient toutes les images du projet
  List<ProjectImage> get allImages => [
    ...(siteSurvey?.images ?? []),
    ...(proposedSolution?.images ?? []),
  ];

  /// Obtient tous les documents du projet
  List<ProjectDocument> get allDocuments => [
    ...(siteSurvey?.documents ?? []),
    ...(proposedSolution?.documents ?? []),
  ];

  /// Avancement moyen des tâches du planning (0–100), hors tâches annulées.
  /// `null` s'il n'y a aucune tâche à suivre.
  double? get ganttProgress {
    final tasks = (ganttTasks ?? const <GanttTask>[])
        .where((t) => t.status != TaskStatus.cancelled)
        .toList();
    if (tasks.isEmpty) return null;
    final total = tasks.fold<double>(
      0,
      (sum, t) => sum + (t.status == TaskStatus.completed ? 100 : (t.completionPercentage ?? 0)).clamp(0, 100),
    );
    return total / tasks.length;
  }

  /// Pourcentage de complétion global.
  ///
  /// Un projet terminé vaut 100 %. Sinon : complétude du dossier (6 rubriques
  /// renseignées) et, dès que le planning contient des tâches, avancement réel
  /// de ces tâches, pondérés à parts égales.
  double get completionPercentage {
    if (status == ProjectStatus.completed) return 100;
    final sections = [
      identification.isComplete ? 1.0 : 0.0,
      (objective?.isNotEmpty ?? false) ? 1.0 : 0.0,
      siteSurvey?.isComplete == true ? 1.0 : 0.0,
      proposedSolution?.isComplete == true ? 1.0 : 0.0,
      pricingProposal?.isEmpty == false ? 1.0 : 0.0,
      (ganttTasks?.isNotEmpty ?? false) ? 1.0 : 0.0,
    ];
    final docs = sections.reduce((a, b) => a + b) / sections.length * 100;
    final progress = ganttProgress;
    if (progress == null) return docs;
    return (docs + progress) / 2;
  }

  @override
  String toString() => 'Project($id, $displayName, $status, ${completionPercentage.toStringAsFixed(0)}%)';
}
