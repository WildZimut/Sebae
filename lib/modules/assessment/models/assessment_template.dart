import 'package:equatable/equatable.dart';
import 'package:uuid/uuid.dart';
import 'assessment_structure.dart';
import 'theme.dart' as assessment_theme;
import 'question.dart' as assessment_question;



/// Modèle pour un template d'assessment
/// 
/// Un template contient une structure complète (thèmes, questions, etc.)
/// et peut être réutilisé pour créer plusieurs assessments pour différents IVs.
class AssessmentTemplate extends Equatable {
  /// Identifiant unique du template
  final String id;
  
  /// Nom du template (ex: "Assessment Technique", "Assessment Commercial")
  final String name;
  
  /// Description du template
  final String description;
  
  /// Structure de l'assessment (thèmes, questions, types de réponses)
  final AssessmentStructure structure;
  
  /// Date de création
  final DateTime created;
  
  /// Date de dernière modification
  final DateTime? updated;
  
  /// Indique si c'est le template par défaut
  final bool isDefault;
  
  /// Version du template
  final String version;

  AssessmentTemplate({
    String? id,
    required this.name,
    this.description = '',
    required this.structure,
    DateTime? created,
    this.updated,
    this.isDefault = false,
    this.version = '1.0.0',
  }) : id = id ?? const Uuid().v4(),
       created = created ?? DateTime.now();

  @override
  List<Object?> get props => [id, name, description, structure, created, updated, isDefault, version];

  /// Créer un AssessmentTemplate depuis un Map (JSON)
  factory AssessmentTemplate.fromJson(Map<String, dynamic> json) {
    return AssessmentTemplate(
      id: json['id'] as String?,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      structure: AssessmentStructure.fromJson(
        json['structure'] as Map<String, dynamic>
      ),
      created: json['created'] != null 
          ? DateTime.parse(json['created'] as String) 
          : DateTime.now(),
      updated: json['updated'] != null 
          ? DateTime.parse(json['updated'] as String) 
          : null,
      isDefault: json['isDefault'] as bool? ?? false,
      version: json['version'] as String? ?? '1.0.0',
    );
  }

  /// Convertir en Map pour la sérialisation JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'structure': structure.toJson(),
      'created': created.toIso8601String(),
      'updated': updated?.toIso8601String(),
      'isDefault': isDefault,
      'version': version,
    };
  }

  /// Créer une copie avec des modifications
  AssessmentTemplate copyWith({
    String? id,
    String? name,
    String? description,
    AssessmentStructure? structure,
    DateTime? created,
    DateTime? updated,
    bool? isDefault,
    String? version,
  }) {
    return AssessmentTemplate(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      structure: structure ?? this.structure,
      created: created ?? this.created,
      updated: updated ?? this.updated,
      isDefault: isDefault ?? this.isDefault,
      version: version ?? this.version,
    );
  }

  /// Obtenir le nombre total de thèmes
  int get themeCount => structure.themeCount;
  
  /// Obtenir le nombre total de questions
  int get totalQuestionCount => structure.totalQuestionCount;
  
  /// Obtenir la liste des thèmes triés
  List<assessment_theme.Theme> get sortedThemes => structure.sortedThemes;
  
  /// Obtenir un thème par son ID
  assessment_theme.Theme? getTheme(String themeId) => structure.getTheme(themeId);
  
  /// Obtenir toutes les questions
  List<assessment_question.Question> get allQuestions => structure.allQuestions;
  
  /// Vérifier si le template est vide (aucun thème)
  bool get isEmpty => structure.themes.isEmpty;
  
  /// Marquer comme template par défaut
  AssessmentTemplate markAsDefault() {
    return copyWith(isDefault: true);
  }
  
  /// Marquer comme non-par-défaut
  AssessmentTemplate markAsNotDefault() {
    return copyWith(isDefault: false);
  }
  
  /// Mettre à jour la version
  AssessmentTemplate updateVersion(String newVersion) {
    return copyWith(version: newVersion, updated: DateTime.now());
  }
  
  @override
  String toString() => name;
}
