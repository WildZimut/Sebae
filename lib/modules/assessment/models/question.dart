import 'package:equatable/equatable.dart';
import 'package:uuid/uuid.dart';

import 'question_type.dart';

List<String>? _strings(Object? v) =>
    v is List ? [for (final e in v) '$e'] : null;

/// Question d'un formulaire.
class Question extends Equatable {
  final String id;
  final String text;
  final String? description;
  final QuestionType type;
  final bool required;
  final int order;

  // Texte
  final String? placeholder;
  final bool longText;
  final int? maxLength;

  // Nombre, échelle, étoiles
  final num? min;
  final num? max;
  final Map<int, String>? labels;

  // Choix, classement, colonnes d'une grille Likert
  final List<String>? options;
  final bool allowOther;
  final bool dropdown;
  final int? minSelections;
  final int? maxSelections;

  // Oui / Non
  final String? trueLabel;
  final String? falseLabel;

  /// Énoncés (lignes) d'une grille Likert.
  final List<String>? statements;

  // Tableau de saisie
  final List<TableColumn>? columns;
  final List<Map<String, dynamic>>? rows;
  final bool allowAddRows;
  final bool allowRemoveRows;

  // Notation
  final double points;
  final List<String>? correctAnswers;

  // Affichage conditionnel (branchement)
  final String? showIfQuestionId;
  final List<String>? showIfValues;

  Question({
    String? id,
    required this.text,
    this.description,
    required this.type,
    this.required = false,
    this.order = 1,
    this.placeholder,
    this.longText = true,
    this.maxLength,
    this.min,
    this.max,
    this.labels,
    this.options,
    this.allowOther = false,
    this.dropdown = false,
    this.minSelections,
    this.maxSelections,
    this.trueLabel,
    this.falseLabel,
    this.statements,
    this.columns,
    this.rows,
    this.allowAddRows = true,
    this.allowRemoveRows = true,
    this.points = 0,
    this.correctAnswers,
    this.showIfQuestionId,
    this.showIfValues,
  }) : id = id ?? const Uuid().v4();

  /// Question neuve avec des valeurs de départ utilisables immédiatement.
  factory Question.blank(QuestionType type, {int order = 1}) => Question(
    text: '',
    type: type,
    order: order,
    longText: false,
    options: switch (type) {
      QuestionType.likert => ['Pas du tout', 'Peu', 'Plutôt', 'Tout à fait'],
      _ when type.hasOptions => ['Option 1', 'Option 2'],
      _ => null,
    },
    statements: type == QuestionType.likert ? ['Énoncé 1', 'Énoncé 2'] : null,
    columns: type == QuestionType.table
        ? const [
            TableColumn(name: 'Élément', type: QuestionType.text),
            TableColumn(name: 'Commentaire', type: QuestionType.text),
          ]
        : null,
    min: type == QuestionType.scale ? 1 : null,
    max: type == QuestionType.scale || type == QuestionType.rating ? 5 : null,
  );

  factory Question.fromJson(Map<String, dynamic> json) => Question(
    id: json['id'] as String?,
    text: json['text'] as String? ?? '',
    description: json['description'] as String?,
    type: QuestionTypeExtension.fromJson(json['type'] as String),
    required: json['required'] as bool? ?? false,
    order: (json['order'] as num?)?.toInt() ?? 1,
    placeholder: json['placeholder'] as String?,
    longText: json['longText'] as bool? ?? true,
    maxLength: (json['maxLength'] as num?)?.toInt(),
    min: json['min'] as num?,
    max: json['max'] as num?,
    labels: (json['labels'] as Map?)?.map(
      (k, v) => MapEntry(int.parse('$k'), '$v'),
    ),
    options: _strings(json['options']),
    allowOther: json['allowOther'] as bool? ?? false,
    dropdown: json['dropdown'] as bool? ?? false,
    minSelections: (json['minSelections'] as num?)?.toInt(),
    maxSelections: (json['maxSelections'] as num?)?.toInt(),
    trueLabel: json['trueLabel'] as String?,
    falseLabel: json['falseLabel'] as String?,
    statements: _strings(json['statements']),
    columns: (json['columns'] as List?)
        ?.map((c) => TableColumn.fromJson(Map<String, dynamic>.from(c as Map)))
        .toList(),
    rows: (json['rows'] as List?)
        ?.map((r) => Map<String, dynamic>.from(r as Map))
        .toList(),
    allowAddRows: json['allowAddRows'] as bool? ?? true,
    allowRemoveRows: json['allowRemoveRows'] as bool? ?? true,
    points: (json['points'] as num?)?.toDouble() ?? 0,
    correctAnswers: _strings(json['correctAnswers']),
    showIfQuestionId: json['showIfQuestionId'] as String?,
    showIfValues: _strings(json['showIfValues']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    if (description != null) 'description': description,
    'type': type.toJson(),
    'required': required,
    'order': order,
    if (placeholder != null) 'placeholder': placeholder,
    'longText': longText,
    if (maxLength != null) 'maxLength': maxLength,
    if (min != null) 'min': min,
    if (max != null) 'max': max,
    if (labels != null)
      'labels': labels!.map((k, v) => MapEntry('$k', v)),
    if (options != null) 'options': options,
    'allowOther': allowOther,
    'dropdown': dropdown,
    if (minSelections != null) 'minSelections': minSelections,
    if (maxSelections != null) 'maxSelections': maxSelections,
    if (trueLabel != null) 'trueLabel': trueLabel,
    if (falseLabel != null) 'falseLabel': falseLabel,
    if (statements != null) 'statements': statements,
    if (columns != null) 'columns': [for (final c in columns!) c.toJson()],
    if (rows != null) 'rows': rows,
    'allowAddRows': allowAddRows,
    'allowRemoveRows': allowRemoveRows,
    'points': points,
    if (correctAnswers != null) 'correctAnswers': correctAnswers,
    if (showIfQuestionId != null) 'showIfQuestionId': showIfQuestionId,
    if (showIfValues != null) 'showIfValues': showIfValues,
  };

  /// Copie modifiée à partir de clés JSON ; une valeur `null` efface le champ.
  Question update(Map<String, dynamic> changes) {
    final json = toJson()..addAll(changes);
    json.removeWhere((_, v) => v == null);
    return Question.fromJson(json);
  }

  @override
  List<Object?> get props => [
    id, text, description, type, required, order, placeholder, longText,
    maxLength, min, max, labels, options, allowOther, dropdown, minSelections,
    maxSelections, trueLabel, falseLabel, statements, columns, rows,
    allowAddRows, allowRemoveRows, points, correctAnswers, showIfQuestionId,
    showIfValues,
  ];
}

/// Colonne d'un tableau de saisie.
class TableColumn extends Equatable {
  final String name;
  final QuestionType type;
  final List<String>? options;
  final bool required;
  final num? min;
  final num? max;

  const TableColumn({
    required this.name,
    required this.type,
    this.options,
    this.required = false,
    this.min,
    this.max,
  });

  factory TableColumn.fromJson(Map<String, dynamic> json) => TableColumn(
    name: json['name'] as String? ?? '',
    type: QuestionTypeExtension.fromJson(json['type'] as String? ?? 'text'),
    options: _strings(json['options']),
    required: json['required'] as bool? ?? false,
    min: json['min'] as num?,
    max: json['max'] as num?,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'type': type.toJson(),
    if (options != null) 'options': options,
    'required': required,
    if (min != null) 'min': min,
    if (max != null) 'max': max,
  };

  /// Bornes d'une colonne « note » (0 à 10 par défaut).
  int get scaleMin => (min ?? 0).toInt();
  int get scaleMax {
    final value = (max ?? 10).toInt();
    return value > scaleMin ? value : scaleMin + 1;
  }

  @override
  List<Object?> get props => [name, type, options, required, min, max];
}
