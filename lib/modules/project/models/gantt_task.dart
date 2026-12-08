import 'package:equatable/equatable.dart';

/// Statut d'une tâche
enum TaskStatus {
  notStarted,      // Non commencé
  inProgress,      // En cours
  completed,       // Terminée
  delayed,         // En retard
  cancelled,       // Annulée
  onHold,          // En attente
}

/// Extension pour TaskStatus
extension TaskStatusExtension on TaskStatus {
  /// Obtient le nom du statut
  String get name {
    switch (this) {
      case TaskStatus.notStarted:
        return 'Non commencé';
      case TaskStatus.inProgress:
        return 'En cours';
      case TaskStatus.completed:
        return 'Terminée';
      case TaskStatus.delayed:
        return 'En retard';
      case TaskStatus.cancelled:
        return 'Annulée';
      case TaskStatus.onHold:
        return 'En attente';
    }
  }

  /// Obtient la couleur associée
  int get colorValue {
    switch (this) {
      case TaskStatus.notStarted:
        return 0xFF9E9E9E; // Gris
      case TaskStatus.inProgress:
        return 0xFF2196F3; // Bleu
      case TaskStatus.completed:
        return 0xFF4CAF50; // Vert
      case TaskStatus.delayed:
        return 0xFFF44336; // Rouge
      case TaskStatus.cancelled:
        return 0xFF607D8B; // Bleu gris
      case TaskStatus.onHold:
        return 0xFFFF9800; // Orange
    }
  }

  /// Convertit en JSON
  String toJsonString() {
    return toString().split('.').last;
  }

  /// Crée depuis JSON
  static TaskStatus fromJsonString(String value) {
    switch (value) {
      case 'notStarted':
        return TaskStatus.notStarted;
      case 'inProgress':
        return TaskStatus.inProgress;
      case 'completed':
        return TaskStatus.completed;
      case 'delayed':
        return TaskStatus.delayed;
      case 'cancelled':
        return TaskStatus.cancelled;
      case 'onHold':
        return TaskStatus.onHold;
      default:
        return TaskStatus.notStarted;
    }
  }
}

/// Tâche pour le diagramme de GANTT
class GanttTask extends Equatable {
  /// ID unique de la tâche
  final String? id;

  /// Nom de la tâche
  final String? name;

  /// Description (optionnelle)
  final String? description;

  /// Date de début
  final DateTime? startDate;

  /// Date de fin
  final DateTime? endDate;

  /// Statut de la tâche
  final TaskStatus? status;

  /// Pourcentage de complétion (0-100)
  final int? completionPercentage;

  /// Responsable de la tâche
  final String? assignee;

  /// Catégorie/Priorité
  final String? category;

  /// Couleur personnalisée (optionnelle)
  final int? color;

  /// Tâches dépendantes (IDs)
  final List<String>? dependencies;

  /// Tâches enfants (pour les sous-tâches)
  final List<GanttTask>? children;

  /// Position dans le diagramme (pour l'ordre d'affichage)
  final int? position;

  /// Est-ce une tâche principale (milestone)
  final bool? isMilestone;

  /// Date réelle de début (si différente de la planifiée)
  final DateTime? actualStartDate;

  /// Date réelle de fin (si différente de la planifiée)
  final DateTime? actualEndDate;

  const GanttTask({
    this.id,
    this.name,
    this.description,
    this.startDate,
    this.endDate,
    this.status,
    this.completionPercentage,
    this.assignee,
    this.category,
    this.color,
    this.dependencies,
    this.children,
    this.position,
    this.isMilestone,
    this.actualStartDate,
    this.actualEndDate,
  });

  @override
  List<Object?> get props => [
    id,
    name,
    description,
    startDate,
    endDate,
    status,
    completionPercentage,
    assignee,
    category,
    color,
    dependencies,
    children,
    position,
    isMilestone,
    actualStartDate,
    actualEndDate,
  ];

  /// Crée une tâche à partir d'un JSON
  factory GanttTask.fromJson(Map<String, dynamic> json) {
    final dependenciesJson = json['dependencies'] as List? ?? [];
    final childrenJson = json['children'] as List? ?? [];

    return GanttTask(
      id: json['id'] as String?,
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
      status: TaskStatusExtension.fromJsonString(
        json['status'] as String? ?? 'notStarted',
      ),
      completionPercentage: json['completionPercentage'] as int? ?? 0,
      assignee: json['assignee'] as String?,
      category: json['category'] as String?,
      color: json['color'] as int?,
      dependencies: List<String>.from(dependenciesJson),
      children: childrenJson
          .map((child) => GanttTask.fromJson(child as Map<String, dynamic>))
          .toList(),
      position: json['position'] as int? ?? 0,
      isMilestone: json['isMilestone'] as bool? ?? false,
      actualStartDate: json['actualStartDate'] != null
          ? DateTime.parse(json['actualStartDate'] as String)
          : null,
      actualEndDate: json['actualEndDate'] != null
          ? DateTime.parse(json['actualEndDate'] as String)
          : null,
    );
  }

  /// Convertit en JSON
  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (startDate != null) 'startDate': startDate!.toIso8601String(),
      if (endDate != null) 'endDate': endDate!.toIso8601String(),
      if (status != null) 'status': status!.toJsonString(),
      if (completionPercentage != null) 'completionPercentage': completionPercentage,
      if (assignee != null) 'assignee': assignee,
      if (category != null) 'category': category,
      if (color != null) 'color': color,
      if (dependencies != null) 'dependencies': dependencies,
      if (children != null) 'children': children!.map((child) => child.toJson()).toList(),
      if (position != null) 'position': position,
      if (isMilestone != null) 'isMilestone': isMilestone,
      if (actualStartDate != null) 'actualStartDate': actualStartDate!.toIso8601String(),
      if (actualEndDate != null) 'actualEndDate': actualEndDate!.toIso8601String(),
    };
  }

  /// Crée une copie avec des modifications
  GanttTask copyWith({
    String? id,
    String? name,
    String? description,
    DateTime? startDate,
    DateTime? endDate,
    TaskStatus? status,
    int? completionPercentage,
    String? assignee,
    String? category,
    int? color,
    List<String>? dependencies,
    List<GanttTask>? children,
    int? position,
    bool? isMilestone,
    DateTime? actualStartDate,
    DateTime? actualEndDate,
  }) {
    return GanttTask(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      status: status ?? this.status,
      completionPercentage: completionPercentage ?? this.completionPercentage,
      assignee: assignee ?? this.assignee,
      category: category ?? this.category,
      color: color ?? this.color,
      dependencies: dependencies ?? this.dependencies,
      children: children ?? this.children,
      position: position ?? this.position,
      isMilestone: isMilestone ?? this.isMilestone,
      actualStartDate: actualStartDate ?? this.actualStartDate,
      actualEndDate: actualEndDate ?? this.actualEndDate,
    );
  }

  /// Obtient la durée en jours
  int? get durationDays {
    if (startDate == null || endDate == null) return null;
    return endDate!.difference(startDate!).inDays + 1;
  }

  /// Vérifie si la tâche est en retard
  bool get isOverdue {
    if (status == TaskStatus.completed) return false;
    if (endDate == null) return false;
    return endDate!.isBefore(DateTime.now());
  }

  /// Vérifie si la tâche a des dépendances
  bool get hasDependencies => (dependencies?.isNotEmpty ?? false);

  /// Vérifie si la tâche a des enfants
  bool get hasChildren => (children?.isNotEmpty ?? false);

  /// Obtient toutes les tâches (y compris les enfants de manière récursive)
  List<GanttTask> get allTasks {
    final all = <GanttTask>[this];
    if (children != null) {
      for (final child in children!) {
        all.addAll(child.allTasks);
      }
    }
    return all;
  }

  /// Obtient le chemin critique (si cette tâche en fait partie)
  bool get isCritical {
    // Une tâche est critique si elle n'a pas de marge
    // Pour simplifier, on considère que les tâches sans marge sont critiques
    // Calcul complexe à faire avec le chemin critique
    return false;
  }

  /// Mettre à jour le statut
  GanttTask updateStatus(TaskStatus newStatus) {
    return copyWith(status: newStatus);
  }

  /// Mettre à jour le pourcentage de complétion
  GanttTask updateCompletion(int percentage) {
    return copyWith(
      completionPercentage: percentage.clamp(0, 100),
      status: percentage >= 100 ? TaskStatus.completed : status,
    );
  }

  /// Ajouter une dépendance
  GanttTask addDependency(String taskId) {
    if (!((dependencies ?? []).contains(taskId))) {
      final newDependencies = List<String>.from(dependencies ?? [])..add(taskId);
      return copyWith(dependencies: newDependencies);
    }
    return this;
  }

  /// Supprimer une dépendance
  GanttTask removeDependency(String taskId) {
    final newDependencies = (dependencies ?? []).where((id) => id != taskId).toList();
    return copyWith(dependencies: newDependencies);
  }

  /// Ajouter un enfant
  GanttTask addChild(GanttTask child) {
    final newChildren = List<GanttTask>.from(children ?? [])..add(child);
    return copyWith(children: newChildren);
  }

  /// Supprimer un enfant par ID
  GanttTask removeChild(String childId) {
    final newChildren = (children ?? []).where((child) => child.id != childId).toList();
    return copyWith(children: newChildren);
  }

  /// Obtenir le chemin de la tâche dans la hiérarchie
  List<String> get path {
    // Retourne la liste des IDs des ancêtres + l'ID de cette tâche
    // Pour simplifier, on retourne juste l'ID
    return [if (id != null) id!];
  }

  @override
  String toString() => 'GanttTask(${name ?? 'null'}, ${startDate?.toIso8601String().split('T').first ?? '?'} - ${endDate?.toIso8601String().split('T').first ?? '?'}, ${status?.name ?? 'unknown'})';
}
