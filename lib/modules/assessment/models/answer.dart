import 'package:equatable/equatable.dart';

import 'question_type.dart';

/// Réponse à une question. Le format JSON est `{"value": ...}`.
sealed class Answer extends Equatable {
  const Answer();

  Object? get value;

  Map<String, dynamic> toJson() => {'value': value};

  @override
  List<Object?> get props => [value];

  /// Décode une réponse. Ne lève jamais : une valeur inattendue est conservée
  /// telle quelle dans un [RawAnswer] pour ne perdre aucune donnée.
  static Answer fromJson(Map<String, dynamic> json, QuestionType? type) {
    final v = json['value'];
    return switch (type) {
      QuestionType.text || QuestionType.date when v is String => TextAnswer(v),
      QuestionType.number when v is num => NumberAnswer(v),
      QuestionType.boolean when v is bool => BooleanAnswer(v),
      QuestionType.select when v is String => SelectAnswer(v),
      QuestionType.multiselect when v is List => MultiSelectAnswer(
        v.map((e) => '$e').toList(),
      ),
      QuestionType.checkbox when v is List => CheckboxAnswer(
        v.map((e) => '$e').toList(),
      ),
      QuestionType.scale || QuestionType.rating when v is num => ScaleAnswer(
        v.toInt(),
      ),
      QuestionType.ranking when v is Map && v.values.every((e) => e is num) =>
        RankingAnswer({
          for (final e in v.entries) '${e.key}': (e.value as num).toInt(),
        }),
      QuestionType.likert when v is Map => LikertAnswer({
        for (final e in v.entries) '${e.key}': '${e.value}',
      }),
      QuestionType.table when v is List && v.every((e) => e is Map) =>
        TableAnswer([for (final row in v) Map<String, dynamic>.from(row as Map)]),
      _ => RawAnswer(v),
    };
  }
}

class RawAnswer extends Answer {
  @override
  final Object? value;
  const RawAnswer(this.value);
}

class TextAnswer extends Answer {
  @override
  final String value;
  const TextAnswer(this.value);
}

class NumberAnswer extends Answer {
  @override
  final num value;
  const NumberAnswer(this.value);
}

class BooleanAnswer extends Answer {
  @override
  final bool value;
  const BooleanAnswer(this.value);
}

class SelectAnswer extends Answer {
  @override
  final String value;
  const SelectAnswer(this.value);
}

class MultiSelectAnswer extends Answer {
  @override
  final List<String> value;
  const MultiSelectAnswer(this.value);
}

class CheckboxAnswer extends Answer {
  @override
  final List<String> value;
  const CheckboxAnswer(this.value);
}

class ScaleAnswer extends Answer {
  @override
  final int value;
  const ScaleAnswer(this.value);
}

/// Classement : option -> rang (1 = en tête).
class RankingAnswer extends Answer {
  @override
  final Map<String, int> value;
  const RankingAnswer(this.value);

  List<String> get sortedOptions {
    final entries = value.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return [for (final e in entries) e.key];
  }
}

/// Grille Likert : énoncé (ligne) -> colonne choisie.
class LikertAnswer extends Answer {
  @override
  final Map<String, String> value;
  const LikertAnswer(this.value);
}

/// Tableau de saisie : une map `nom de colonne -> valeur` par ligne.
class TableAnswer extends Answer {
  @override
  final List<Map<String, dynamic>> value;
  const TableAnswer(this.value);
}
