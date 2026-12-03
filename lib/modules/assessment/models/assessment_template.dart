import 'package:uuid/uuid.dart';

import 'assessment_structure.dart';

/// Formulaire enregistré, réutilisable pour plusieurs commerciaux.
class AssessmentTemplate {
  final String id;
  final String name;
  final String description;
  final AssessmentStructure structure;
  final DateTime created;
  final DateTime? updated;

  AssessmentTemplate({
    String? id,
    required this.name,
    this.description = '',
    required this.structure,
    DateTime? created,
    this.updated,
  }) : id = id ?? const Uuid().v4(),
       created = created ?? DateTime.now();

  factory AssessmentTemplate.fromJson(Map<String, dynamic> json) =>
      AssessmentTemplate(
        id: json['id'] as String?,
        name: json['name'] as String,
        description: json['description'] as String? ?? '',
        structure: AssessmentStructure.fromJson(
          Map<String, dynamic>.from(json['structure'] as Map),
        ),
        created: DateTime.tryParse(json['created'] as String? ?? ''),
        updated: DateTime.tryParse(json['updated'] as String? ?? ''),
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'structure': structure.toJson(),
    'created': created.toIso8601String(),
    'updated': updated?.toIso8601String(),
  };

  AssessmentTemplate copyWith({
    String? name,
    String? description,
    AssessmentStructure? structure,
  }) => AssessmentTemplate(
    id: id,
    name: name ?? this.name,
    description: description ?? this.description,
    structure: structure ?? this.structure,
    created: created,
    updated: DateTime.now(),
  );
}
