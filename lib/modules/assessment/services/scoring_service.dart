import '../models/answer.dart';
import '../models/assessment_structure.dart';
import '../models/question.dart';
import '../models/question_type.dart';
import '../models/user_assessment.dart';

/// Points obtenus sur un ensemble de questions.
class Score {
  final double earned;
  final double max;

  /// Questions à barème qui attendent une note manuelle.
  final int pending;

  const Score({this.earned = 0, this.max = 0, this.pending = 0});

  double? get percent => max > 0 ? earned / max * 100 : null;

  Score operator +(Score other) => Score(
    earned: earned + other.earned,
    max: max + other.max,
    pending: pending + other.pending,
  );
}

/// Règles métier : visibilité, validation, notation et mise en forme.
abstract final class Scoring {
  /// Barème utilisé quand on note une question qui n'en a pas.
  static const defaultManualMax = 5.0;

  static bool _filled(Object? v) => switch (v) {
    null => false,
    String s => s.trim().isNotEmpty,
    List l => l.isNotEmpty,
    Map m => m.isNotEmpty,
    _ => true,
  };

  /// Valeurs choisies, sans les saisies « Autre » vides.
  static List<String> chosen(Answer? a) => switch (a?.value) {
    List l => [
      for (final e in l)
        if ('$e'.trim().isNotEmpty) '$e',
    ],
    String s when s.trim().isNotEmpty => [s],
    bool b => ['$b'],
    num n => [_number(n)],
    _ => const [],
  };

  /// Lignes de tableau préremplies (libellés non modifiables).
  static List<Map<String, dynamic>> fixedRows(Question q) =>
      q.rows ?? const [];

  /// Vrai si la ligne [index] contient une saisie du répondant.
  static bool rowTouched(Question q, int index, Map<String, dynamic> row) {
    final fixed = index < fixedRows(q).length
        ? fixedRows(q)[index]
        : const <String, dynamic>{};
    return (q.columns ?? const []).any(
      (c) => !fixed.containsKey(c.name) && _filled(row[c.name]),
    );
  }

  static bool isAnswered(Question q, Answer? a) {
    if (a == null) return false;
    if (a is TableAnswer) {
      for (var i = 0; i < a.value.length; i++) {
        if (rowTouched(q, i, a.value[i])) return true;
      }
      return false;
    }
    if (q.type.isMultiChoice || q.type == QuestionType.select) {
      return chosen(a).isNotEmpty;
    }
    return _filled(a.value);
  }

  /// Une question conditionnelle n'est affichée que si la question dont elle
  /// dépend est elle-même visible et a reçu une des valeurs attendues.
  static bool isVisible(
    Question q,
    AssessmentStructure structure,
    Map<String, Answer> answers, [
    Set<String>? seen,
  ]) {
    final parentId = q.showIfQuestionId;
    if (parentId == null) return true;
    final parent = structure.getQuestion(parentId);
    if (parent == null) return true;
    final visited = seen ?? <String>{};
    if (!visited.add(q.id)) return true;
    if (!isVisible(parent, structure, answers, visited)) return false;
    final expected = q.showIfValues ?? const [];
    return chosen(answers[parentId]).any(expected.contains);
  }

  /// Message d'erreur à afficher, ou `null` si la réponse est acceptable.
  static String? validate(Question q, Answer? a) {
    if (!isAnswered(q, a)) {
      return q.required ? 'Cette question est obligatoire.' : null;
    }
    if (q.type.isMultiChoice) {
      final count = chosen(a).length;
      final min = q.minSelections ?? 0;
      final max = q.maxSelections ?? 0;
      if (min > 0 && count < min) return 'Choisissez au moins $min réponses.';
      if (max > 0 && count > max) return 'Choisissez au plus $max réponses.';
    }
    if (a is NumberAnswer) {
      if (q.min != null && a.value < q.min!) {
        return 'La valeur minimale est ${_number(q.min!)}.';
      }
      if (q.max != null && a.value > q.max!) {
        return 'La valeur maximale est ${_number(q.max!)}.';
      }
    }
    if (a is LikertAnswer && q.required) {
      if ((q.statements ?? const []).any((s) => !a.value.containsKey(s))) {
        return 'Répondez à chaque ligne de la grille.';
      }
    }
    if (a is TableAnswer) {
      for (var i = 0; i < a.value.length; i++) {
        final row = a.value[i];
        final fixed = i < fixedRows(q).length;
        if (!rowTouched(q, i, row) && !(fixed && q.required)) continue;
        for (final c in q.columns ?? const <TableColumn>[]) {
          if (c.required && !_filled(row[c.name])) {
            return 'Ligne ${i + 1} : la colonne « ${c.name} » est obligatoire.';
          }
        }
      }
    }
    return null;
  }

  static String _norm(String s) => s.trim().toLowerCase();

  /// Note automatique, ou `null` si la question demande une note manuelle.
  static double? autoScore(Question q, Answer? a) {
    final correct = q.correctAnswers ?? const [];
    if (q.points <= 0 || correct.isEmpty) return null;
    final given = chosen(a);
    if (q.type.isMultiChoice) {
      final ok =
          given.toSet().length == correct.toSet().length &&
          given.toSet().containsAll(correct);
      return ok ? q.points : 0;
    }
    switch (q.type) {
      case QuestionType.select:
      case QuestionType.boolean:
        return given.length == 1 && correct.contains(given.first)
            ? q.points
            : 0;
      case QuestionType.text:
        return given.isNotEmpty &&
                correct.map(_norm).contains(_norm(given.first))
            ? q.points
            : 0;
      case QuestionType.number:
        final value = a?.value;
        final ok =
            value is num &&
            correct.any(
              (c) => num.tryParse(c.replaceAll(',', '.')) == value,
            );
        return ok ? q.points : 0;
      default:
        return null;
    }
  }

  static Score questionScore(Question q, UserAssessment a) {
    final manual = a.manualScores[q.id];
    if (q.points <= 0) {
      return manual == null
          ? const Score()
          : Score(
              earned: manual.clamp(0, defaultManualMax).toDouble(),
              max: defaultManualMax,
            );
    }
    final earned = manual ?? autoScore(q, a.answers[q.id]);
    if (earned == null) return const Score(pending: 1);
    return Score(earned: earned.clamp(0, q.points).toDouble(), max: q.points);
  }

  /// Notes par section ; les questions masquées sont ignorées.
  static Map<String, Score> bySection(
    AssessmentStructure structure,
    UserAssessment a,
  ) => {
    for (final section in structure.themes)
      section.id: section.questions
          .where((q) => isVisible(q, structure, a.answers))
          .fold(const Score(), (sum, q) => sum + questionScore(q, a)),
  };

  static Score total(AssessmentStructure structure, UserAssessment a) =>
      bySection(structure, a).values.fold(const Score(), (s, e) => s + e);

  static String _number(num n) =>
      n == n.roundToDouble() ? '${n.round()}' : '$n';

  static String formatNumber(num n) => _number(n);

  static String boolLabel(Question q, bool value) =>
      value ? q.trueLabel ?? 'Oui' : q.falseLabel ?? 'Non';

  /// Réponse lisible sur une ou plusieurs lignes.
  static String format(Question q, Answer? a) {
    if (a == null || !isAnswered(q, a)) return '';
    return switch (a) {
      BooleanAnswer() => boolLabel(q, a.value),
      NumberAnswer() => _number(a.value),
      RankingAnswer() => [
        for (var i = 0; i < a.sortedOptions.length; i++)
          '${i + 1}. ${a.sortedOptions[i]}',
      ].join('\n'),
      LikertAnswer() =>
        a.value.entries.map((e) => '${e.key} : ${e.value}').join('\n'),
      TableAnswer() => [
        for (var i = 0; i < a.value.length; i++)
          if (rowTouched(q, i, a.value[i]))
            [
              for (final c in q.columns ?? const <TableColumn>[])
                if (_filled(a.value[i][c.name]))
                  '${c.name} : ${_cell(a.value[i][c.name])}',
            ].join(' | '),
      ].join('\n'),
      _ => chosen(a).join(', '),
    };
  }

  static String _cell(Object? v) => switch (v) {
    bool b => b ? 'Oui' : 'Non',
    num n => _number(n),
    List l => l.join(', '),
    _ => '$v',
  };

  static String _csvField(String value) {
    // Neutralise les formules à l'ouverture dans un tableur.
    final safe =
        value.startsWith(RegExp(r'[=+\-@]')) && num.tryParse(value) == null
        ? "'$value"
        : value;
    return '"${safe.replaceAll('"', '""')}"';
  }

  static String csv(List<List<String>> rows) =>
      '﻿${rows.map((r) => r.map(_csvField).join(';')).join('\r\n')}';

  /// Une ligne par commercial, une colonne par question (comme l'export Forms).
  static String answersCsv(
    AssessmentStructure structure,
    List<UserAssessment> responses,
  ) {
    final questions = structure.allQuestions;
    return csv([
      [
        'Commercial',
        'Date',
        'Statut',
        'Points',
        'Barème',
        for (final q in questions) q.text,
      ],
      for (final a in responses)
        [
          a.ivName,
          _date(a.assessmentDate),
          a.status.label,
          _number(total(structure, a).earned),
          _number(total(structure, a).max),
          for (final q in questions) format(q, a.answers[q.id]),
        ],
    ]);
  }

  static String _date(DateTime d) =>
      '${'${d.day}'.padLeft(2, '0')}/${'${d.month}'.padLeft(2, '0')}/${d.year}';

  static String formatDate(DateTime d) => _date(d);
}
