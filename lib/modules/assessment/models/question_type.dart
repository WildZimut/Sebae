// ignore_for_file: constant_identifier_names

/// Types de questions.
///
/// `checkbox` est conservé pour relire les anciens modèles : il se comporte
/// comme `multiselect`.
enum QuestionType {
  text,
  number,
  boolean,
  select,
  multiselect,
  checkbox,
  scale,
  ranking,
  table,
  date,
  rating,
  likert,
}

extension QuestionTypeExtension on QuestionType {
  String toJson() => name;

  static QuestionType fromJson(String value) {
    final lower = value.toLowerCase();
    return QuestionType.values.firstWhere(
      (t) => t.name == lower,
      orElse: () => throw ArgumentError('Type de question inconnu : $value'),
    );
  }

  String get label => switch (this) {
    QuestionType.text => 'Texte',
    QuestionType.number => 'Nombre',
    QuestionType.boolean => 'Oui / Non',
    QuestionType.select => 'Choix unique',
    QuestionType.multiselect || QuestionType.checkbox => 'Choix multiples',
    QuestionType.scale => 'Échelle',
    QuestionType.ranking => 'Classement',
    QuestionType.table => 'Tableau de saisie',
    QuestionType.date => 'Date',
    QuestionType.rating => 'Étoiles',
    QuestionType.likert => 'Grille Likert',
  };

  bool get isMultiChoice =>
      this == QuestionType.multiselect || this == QuestionType.checkbox;

  bool get hasOptions =>
      isMultiChoice ||
      this == QuestionType.select ||
      this == QuestionType.ranking ||
      this == QuestionType.likert;
}

enum AssessmentStatus { in_progress, completed, reviewed }

extension AssessmentStatusExtension on AssessmentStatus {
  String toJson() => name;

  static AssessmentStatus fromJson(String value) => AssessmentStatus.values
      .firstWhere(
        (s) => s.name == value.toLowerCase(),
        orElse: () => AssessmentStatus.in_progress,
      );

  String get label => switch (this) {
    AssessmentStatus.in_progress => 'Brouillon',
    AssessmentStatus.completed => 'Envoyée',
    AssessmentStatus.reviewed => 'Évaluée',
  };
}
