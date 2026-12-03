import '../models/answer.dart';
import '../models/assessment_structure.dart';
import '../models/question.dart';
import '../models/question_type.dart';
import '../models/user_assessment.dart';
import 'scoring_service.dart';

/// Une mesure d'un graphique à barres.
class ReportValue {
  final String label;
  final double value;
  final String display;

  const ReportValue(this.label, this.value, this.display);
}

/// Élément visuel du rapport, rendu à l'écran et en PDF.
sealed class ReportChart {
  final String? title;
  const ReportChart([this.title]);
}

/// Barres horizontales comparables, sur l'échelle 0 à [max].
class ReportBars extends ReportChart {
  final List<ReportValue> values;
  final double max;
  const ReportBars(this.values, this.max, [super.title]);
}

/// Histogramme : répartition des notes.
class ReportColumns extends ReportChart {
  final List<ReportValue> values;
  const ReportColumns(this.values, [super.title]);
}

/// Barres empilées à 100 % : une ligne par énoncé, un segment par catégorie.
class ReportStacked extends ReportChart {
  final List<String> categories;
  final List<(String, List<int>)> rows;

  /// Vrai si les catégories sont graduées (colonnes d'une grille Likert).
  final bool ordered;
  const ReportStacked(
    this.categories,
    this.rows, {
    this.ordered = false,
    String? title,
  }) : super(title);
}

/// Carte de chaleur : une ligne par sujet, une colonne par commercial.
class ReportHeatmap extends ReportChart {
  final List<String> columns;
  final List<(String, List<double?>)> rows;
  final double min;
  final double max;
  const ReportHeatmap(
    this.columns,
    this.rows,
    this.min,
    this.max, [
    super.title,
  ]);
}

/// Réponses détaillées (verbatims, tableaux consolidés).
class ReportTable extends ReportChart {
  final List<String> columns;
  final List<List<String>> rows;
  const ReportTable(this.columns, this.rows, [super.title]);
}

class ReportQuestion {
  final String title;
  final int answered;
  final List<ReportChart> charts;
  const ReportQuestion(this.title, this.answered, this.charts);
}

class ReportSection {
  final String title;
  final List<ReportQuestion> questions;
  const ReportSection(this.title, this.questions);
}

class Report {
  final String title;
  final List<String> respondents;

  /// Tendances principales, une phrase chacune.
  final List<String> highlights;

  /// Score moyen par section, en pourcentage ; `null` si rien n'est noté.
  final ReportBars? sectionScores;
  final List<ReportSection> sections;

  const Report({
    required this.title,
    required this.respondents,
    required this.highlights,
    required this.sectionScores,
    required this.sections,
  });
}

/// Agrège les réponses de tous les commerciaux à un formulaire.
abstract final class Reports {
  /// Dernière réponse envoyée de chaque commercial, triées par nom.
  static List<UserAssessment> latestSent(
    String templateId,
    List<UserAssessment> all,
  ) {
    final sent = [
      for (final a in all)
        if (a.templateId == templateId && !a.isDraft) a,
    ]..sort((a, b) => b.assessmentDate.compareTo(a.assessmentDate));
    final latest = <String, UserAssessment>{};
    for (final a in sent) {
      latest.putIfAbsent(a.ivName, () => a);
    }
    return latest.values.toList()..sort((a, b) => a.ivName.compareTo(b.ivName));
  }

  static String _name(UserAssessment a) =>
      a.ivName.isEmpty ? 'Sans nom' : a.ivName;

  static double _mean(Iterable<num> values) =>
      values.fold<double>(0, (s, v) => s + v) / values.length;

  static String _decimal(double v) => v == v.roundToDouble()
      ? '${v.round()}'
      : v.toStringAsFixed(1).replaceAll('.', ',');

  static String _share(int count, int total) => total == 0
      ? '0'
      : '$count (${(count * 100 / total).round()} %)';

  static List<String> _clean(List<String>? values) => {
    for (final v in values ?? const <String>[])
      if (v.trim().isNotEmpty) v,
  }.toList();

  static String _cell(Object? v) => switch (v) {
    null => '',
    bool b => b ? 'Oui' : 'Non',
    num n => Scoring.formatNumber(n),
    List l => l.join(', '),
    _ => '$v',
  };

  static Report build(
    AssessmentStructure structure,
    List<UserAssessment> responses,
  ) {
    final highlights = <String>[];
    final sections = <ReportSection>[];

    for (final section in structure.themes) {
      final questions = <ReportQuestion>[];
      for (final q in section.questions) {
        final answered = [
          for (final a in responses)
            if (Scoring.isAnswered(q, a.answers[q.id])) a,
        ];
        questions.add(
          ReportQuestion(
            q.text,
            answered.length,
            answered.isEmpty ? const [] : _charts(q, answered, highlights),
          ),
        );
      }
      if (questions.isNotEmpty) {
        sections.add(ReportSection(section.title, questions));
      }
    }

    final scores = <ReportValue>[];
    for (final section in structure.themes) {
      final percents = [
        for (final a in responses)
          Scoring.bySection(structure, a)[section.id]?.percent,
      ].nonNulls.toList();
      if (percents.isEmpty) continue;
      final mean = _mean(percents);
      scores.add(ReportValue(section.title, mean, '${mean.round()} %'));
    }

    return Report(
      title: structure.title,
      respondents: [for (final a in responses) _name(a)],
      highlights: highlights,
      sectionScores: scores.isEmpty ? null : ReportBars(scores, 100),
      sections: sections,
    );
  }

  static List<ReportChart> _charts(
    Question q,
    List<UserAssessment> answered,
    List<String> highlights,
  ) {
    final total = answered.length;
    switch (q.type) {
      case QuestionType.boolean:
        final yes = answered
            .where((a) => a.answers[q.id]!.value == true)
            .length;
        highlights.add(
          '${q.text} : ${Scoring.boolLabel(q, true)} pour '
          '${_share(yes, total)}',
        );
        return [
          ReportStacked(
            [Scoring.boolLabel(q, true), Scoring.boolLabel(q, false)],
            [
              ('Réponses', [yes, total - yes]),
            ],
          ),
        ];

      case QuestionType.select:
      case QuestionType.multiselect:
      case QuestionType.checkbox:
        final options = _clean(q.options);
        final counts = {for (final o in options) o: 0};
        final others = <List<String>>[];
        for (final a in answered) {
          var hasOther = false;
          for (final value in Scoring.chosen(a.answers[q.id])) {
            if (counts.containsKey(value)) {
              counts[value] = counts[value]! + 1;
            } else {
              hasOther = true;
              others.add([_name(a), value]);
            }
          }
          if (hasOther) counts['Autre'] = (counts['Autre'] ?? 0) + 1;
        }
        final sorted = counts.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        final top = [
          for (final e in sorted.take(q.type == QuestionType.select ? 1 : 3))
            if (e.value > 0) '${e.key} ${_share(e.value, total)}',
        ];
        if (top.isNotEmpty) highlights.add('${q.text} : ${top.join(', ')}');
        return [
          ReportBars([
            for (final e in sorted)
              ReportValue(e.key, e.value.toDouble(), _share(e.value, total)),
          ], total.toDouble()),
          if (others.isNotEmpty)
            ReportTable(const ['IV', 'Autre réponse'], others),
        ];

      case QuestionType.scale:
      case QuestionType.rating:
      case QuestionType.number:
        final values = [
          for (final a in answered)
            if (a.answers[q.id]!.value case final num n) n,
        ];
        if (values.isEmpty) return const [];
        final mean = _mean(values);
        final low = values.reduce((a, b) => a < b ? a : b);
        final high = values.reduce((a, b) => a > b ? a : b);
        final summary =
            'Moyenne ${_decimal(mean)} · min ${Scoring.formatNumber(low)} · '
            'max ${Scoring.formatNumber(high)}';
        highlights.add('${q.text} : moyenne ${_decimal(mean)}');
        if (q.type == QuestionType.number) {
          return [
            ReportBars(
              [
                for (final a in answered)
                  if (a.answers[q.id]!.value case final num n)
                    ReportValue(
                      _name(a),
                      n < 0 ? 0 : n.toDouble(),
                      Scoring.formatNumber(n),
                    ),
              ],
              high > 0 ? high.toDouble() : 1,
              summary,
            ),
          ];
        }
        final min = q.type == QuestionType.rating ? 1 : (q.min ?? 1).toInt();
        final max = (q.max ?? 5).toInt();
        return [
          ReportColumns([
            for (var i = min; i <= max; i++)
              ReportValue(
                '$i',
                values.where((v) => v == i).length.toDouble(),
                '${values.where((v) => v == i).length}',
              ),
          ], summary),
        ];

      case QuestionType.ranking:
        final ranks = <String, List<int>>{};
        for (final a in answered) {
          final answer = a.answers[q.id];
          if (answer is! RankingAnswer) continue;
          for (final e in answer.value.entries) {
            ranks.putIfAbsent(e.key, () => []).add(e.value);
          }
        }
        if (ranks.isEmpty) return const [];
        final means = [for (final e in ranks.entries) (e.key, _mean(e.value))]
          ..sort((a, b) => a.$2.compareTo(b.$2));
        highlights.add(
          '${q.text} : en tête ${means.take(3).map((m) => m.$1).join(', ')}',
        );
        final size = ranks.length;
        return [
          ReportBars(
            [
              for (final m in means)
                ReportValue(m.$1, size + 1 - m.$2, 'rang ${_decimal(m.$2)}'),
            ],
            size.toDouble(),
            'Rang moyen (barre longue = prioritaire)',
          ),
        ];

      case QuestionType.likert:
        final options = _clean(q.options);
        return [
          ReportStacked(options, [
            for (final statement in _clean(q.statements))
              (
                statement,
                [
                  for (final option in options)
                    answered.where((a) {
                      final answer = a.answers[q.id];
                      return answer is LikertAnswer &&
                          answer.value[statement] == option;
                    }).length,
                ],
              ),
          ], ordered: true),
        ];

      case QuestionType.table:
        return _tableCharts(q, answered, highlights);

      case QuestionType.text:
      case QuestionType.date:
        return [
          ReportTable(const ['IV', 'Réponse'], [
            for (final a in answered)
              [_name(a), Scoring.format(q, a.answers[q.id])],
          ]),
        ];
    }
  }

  static List<ReportChart> _tableCharts(
    Question q,
    List<UserAssessment> answered,
    List<String> highlights,
  ) {
    final columns = [
      for (final c in q.columns ?? const <TableColumn>[])
        if (c.name.trim().isNotEmpty) c,
    ];
    final fixed = Scoring.fixedRows(q);
    // Lignes réellement saisies : (commercial, index, valeurs).
    final rows = <(UserAssessment, int, Map<String, dynamic>)>[];
    for (final a in answered) {
      final answer = a.answers[q.id];
      if (answer is! TableAnswer) continue;
      for (var i = 0; i < answer.value.length; i++) {
        if (!Scoring.rowTouched(q, i, answer.value[i])) continue;
        rows.add((
          a,
          i,
          {...answer.value[i], if (i < fixed.length) ...fixed[i]},
        ));
      }
    }

    // Colonne qui porte les libellés préremplis.
    final labelColumn = columns
        .where((c) => fixed.any((row) => row.containsKey(c.name)))
        .map((c) => c.name)
        .firstOrNull;
    final charts = <ReportChart>[];
    var needsDetail = fixed.isEmpty || rows.any((r) => r.$2 >= fixed.length);

    for (final c in columns) {
      if (c.name == labelColumn) continue;
      final numeric =
          c.type == QuestionType.number ||
          c.type == QuestionType.scale ||
          c.type == QuestionType.rating;
      final categories = c.type == QuestionType.boolean
          ? const ['Oui', 'Non']
          : c.type == QuestionType.select || c.type.isMultiChoice
          ? _clean(c.options)
          : const <String>[];
      if (!numeric && categories.isEmpty) needsDetail = true;

      List<String> picked(Map<String, dynamic> row) => switch (row[c.name]) {
        null => const [],
        List l => [for (final e in l) '$e'],
        final v => [_cell(v)],
      };

      if (labelColumn != null) {
        final labels = [
          for (var i = 0; i < fixed.length; i++)
            (i, '${fixed[i][labelColumn] ?? 'Ligne ${i + 1}'}'),
        ];
        if (numeric) {
          final heat = <(String, List<double?>)>[];
          final means = <(String, double)>[];
          for (final (i, label) in labels) {
            double? valueOf(UserAssessment a) {
              for (final r in rows) {
                if (identical(r.$1, a) && r.$2 == i) {
                  final v = r.$3[c.name];
                  if (v is num) return v.toDouble();
                }
              }
              return null;
            }

            final values = [for (final a in answered) valueOf(a)];
            final present = values.nonNulls.toList();
            final mean = present.isEmpty ? null : _mean(present);
            if (mean != null) means.add((label, mean));
            heat.add((label, [...values, mean]));
          }
          if (means.isEmpty) continue;
          means.sort((a, b) => a.$2.compareTo(b.$2));
          final low = c.type == QuestionType.number
              ? 0.0
              : c.scaleMin.toDouble();
          var high = c.type == QuestionType.number
              ? means.last.$2
              : c.scaleMax.toDouble();
          if (c.type == QuestionType.number) {
            for (final row in heat) {
              for (final v in row.$2.nonNulls) {
                if (v > high) high = v;
              }
            }
          } else {
            highlights.add(
              '${q.text} : plus faibles — ${means.take(2).map((m) => '${m.$1} (${_decimal(m.$2)}/${c.scaleMax})').join(', ')}',
            );
          }
          charts.add(
            ReportHeatmap(
              [for (final a in answered) _name(a), 'Moy.'],
              heat,
              low,
              high > low ? high : low + 1,
              c.name,
            ),
          );
        } else if (categories.isNotEmpty) {
          charts.add(
            ReportStacked(categories, [
              for (final (i, label) in labels)
                (
                  label,
                  [
                    for (final category in categories)
                      rows
                          .where(
                            (r) =>
                                r.$2 == i && picked(r.$3).contains(category),
                          )
                          .length,
                  ],
                ),
            ], title: c.name),
          );
        }
      } else if (categories.isNotEmpty) {
        final counts = [
          for (final category in categories)
            (
              category,
              rows.where((r) => picked(r.$3).contains(category)).length,
            ),
        ]..sort((a, b) => b.$2.compareTo(a.$2));
        if (counts.first.$2 == 0) continue;
        final total = counts.fold<int>(0, (s, e) => s + e.$2);
        highlights.add(
          '${q.text} — ${c.name} : surtout ${counts.first.$1} '
          '${_share(counts.first.$2, total)}',
        );
        charts.add(
          ReportBars(
            [
              for (final e in counts)
                ReportValue(e.$1, e.$2.toDouble(), _share(e.$2, total)),
            ],
            counts.first.$2.toDouble(),
            c.name,
          ),
        );
      } else if (numeric) {
        final values = [
          for (final r in rows)
            if (r.$3[c.name] case final num n) n,
        ];
        if (values.isEmpty) continue;
        needsDetail = true;
        highlights.add(
          '${q.text} — ${c.name} : moyenne ${_decimal(_mean(values))}',
        );
      }
    }

    if (needsDetail && rows.isNotEmpty) {
      charts.add(
        ReportTable(
          ['IV', for (final c in columns) c.name],
          [
            for (final r in rows)
              [_name(r.$1), for (final c in columns) _cell(r.$3[c.name])],
          ],
          'Détail des saisies',
        ),
      );
    }
    return charts;
  }
}
