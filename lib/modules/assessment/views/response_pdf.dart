import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/answer.dart';
import '../models/assessment_structure.dart';
import '../models/question.dart';
import '../models/question_type.dart';
import '../models/section.dart';
import '../models/user_assessment.dart';
import '../services/scoring_service.dart';
import '../widgets/question_input.dart' show cleanOptions;
import 'file_actions.dart';
import 'review_screen.dart' show scoreText;

const _primary = PdfColors.blue800;
const _line = PdfColors.grey400;
const _stripe = PdfColors.grey100;

/// Demande le contenu voulu puis enregistre le PDF d'une réponse.
Future<void> exportResponsePdf(
  BuildContext context,
  AssessmentStructure structure,
  UserAssessment response,
) async {
  final withEvaluation = await showDialog<bool>(
    context: context,
    builder: (dialog) => SimpleDialog(
      title: const Text('Exporter en PDF'),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Questionnaire rempli (sans notation)'),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Avec notes, commentaires et synthèse'),
        ),
      ],
    ),
  );
  if (withEvaluation == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    final bytes = await buildResponsePdf(
      structure,
      response,
      withEvaluation: withEvaluation,
    );
    if (!context.mounted) return;
    final name = response.ivName.isEmpty ? 'Sans nom' : response.ivName;
    final date = response.assessmentDate.toIso8601String().substring(0, 10);
    await saveBytesFile(
      context,
      fileName: 'ServiceSurvey - $name $date',
      extension: 'pdf',
      mimeType: 'application/pdf',
      bytes: bytes,
    );
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Export impossible : $e')));
  }
}

Future<pw.Font> _font(String style) async => pw.Font.ttf(
  await rootBundle.load('assets/fonts/LiberationSans-$style.ttf'),
);

/// Police embarquée des PDF du module.
Future<pw.ThemeData> pdfTheme() async => pw.ThemeData.withFont(
  base: await _font('Regular'),
  bold: await _font('Bold'),
  italic: await _font('Italic'),
);

/// Met en page une réponse comme le questionnaire : sections, questions
/// numérotées, choix cochés, grilles et tableaux.
Future<Uint8List> buildResponsePdf(
  AssessmentStructure structure,
  UserAssessment response, {
  required bool withEvaluation,
}) async {
  final theme = await pdfTheme();
  final document = pw.Document();
  document.addPage(
    pw.MultiPage(
      theme: theme,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      maxPages: 300,
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Page ${context.pageNumber} / ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
      ),
      build: (_) => _content(structure, response, withEvaluation),
    ),
  );
  return document.save();
}

List<pw.Widget> _content(
  AssessmentStructure structure,
  UserAssessment a,
  bool withEvaluation,
) {
  final scores = Scoring.bySection(structure, a);
  final widgets = <pw.Widget>[
    pw.Text(
      structure.title,
      style: pw.TextStyle(
        fontSize: 20,
        fontWeight: pw.FontWeight.bold,
        color: _primary,
      ),
    ),
    if (structure.description.isNotEmpty) pw.Text(structure.description),
    pw.SizedBox(height: 10),
    _box(
      'Commercial (IV) : ${a.ivName.isEmpty ? 'Sans nom' : a.ivName}\n'
      'Date : ${Scoring.formatDate(a.assessmentDate)}'
      '${withEvaluation ? '\nTotal : ${scoreText(Scoring.total(structure, a))}' : ''}',
    ),
    if (withEvaluation && a.notes.trim().isNotEmpty) ...[
      pw.SizedBox(height: 8),
      pw.Text(
        'Synthèse et plan d’actions',
        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
      ),
      _long(a.notes),
    ],
  ];

  var number = 0;
  for (final FormSection section in structure.themes) {
    final questions = [
      for (final q in section.questions)
        if (Scoring.isVisible(q, structure, a.answers)) q,
    ];
    if (questions.isEmpty) continue;
    widgets.addAll([
      pw.NewPage(freeSpace: 130),
      pw.SizedBox(height: 16),
      pw.Container(
        width: double.infinity,
        color: _primary,
        padding: const pw.EdgeInsets.all(8),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              withEvaluation
                  ? '${section.title} · ${scoreText(scores[section.id]!)}'
                  : section.title,
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
            ),
            if (section.description.isNotEmpty)
              pw.Text(
                section.description,
                style: const pw.TextStyle(color: PdfColors.white),
              ),
          ],
        ),
      ),
    ]);
    for (final q in questions) {
      number++;
      widgets.addAll([
        pw.NewPage(freeSpace: 80),
        pw.SizedBox(height: 12),
        pw.Text(
          '$number. ${q.text}${q.required ? ' *' : ''}',
          style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
        ),
        if (q.description != null) _small(q.description!),
        pw.SizedBox(height: 5),
        ..._answer(q, a.answers[q.id]),
        if (withEvaluation) ..._evaluation(q, a),
      ]);
    }
  }
  return widgets;
}

pw.Widget _small(String text) => pw.Text(
  text,
  style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
);

pw.Widget _box(String text) => pw.Container(
  width: double.infinity,
  padding: const pw.EdgeInsets.all(8),
  decoration: pw.BoxDecoration(border: pw.Border.all(color: _line)),
  child: pw.Text(text.isEmpty ? ' ' : text),
);

/// Encadré pour un texte court ; un long texte reste libre pour pouvoir se
/// poursuivre sur la page suivante.
pw.Widget _long(String text) =>
    text.length < 600 && '\n'.allMatches(text).length < 10
    ? _box(text)
    : pw.Text(text, overflow: pw.TextOverflow.span);

pw.Widget _mark({required bool selected, required bool round}) => pw.Container(
  width: 10,
  height: 10,
  alignment: pw.Alignment.center,
  decoration: pw.BoxDecoration(
    shape: round ? pw.BoxShape.circle : pw.BoxShape.rectangle,
    border: pw.Border.all(color: selected ? _primary : PdfColors.grey600),
  ),
  child: selected
      ? pw.Container(
          width: 6,
          height: 6,
          decoration: pw.BoxDecoration(
            shape: round ? pw.BoxShape.circle : pw.BoxShape.rectangle,
            color: _primary,
          ),
        )
      : null,
);

pw.Widget _choice(String label, bool selected, bool round) => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(vertical: 2),
  child: pw.Row(
    children: [
      _mark(selected: selected, round: round),
      pw.SizedBox(width: 7),
      pw.Expanded(child: pw.Text(label)),
    ],
  ),
);

List<pw.Widget> _answer(Question q, Answer? answer) {
  final chosen = Scoring.chosen(answer);
  switch (q.type) {
    case QuestionType.boolean:
      return [
        for (final v in const [true, false])
          _choice(Scoring.boolLabel(q, v), chosen.contains('$v'), true),
      ];
    case QuestionType.select:
    case QuestionType.multiselect:
    case QuestionType.checkbox:
      final options = cleanOptions(q.options);
      final round = q.type == QuestionType.select;
      return [
        for (final o in options) _choice(o, chosen.contains(o), round),
        for (final other in chosen)
          if (!options.contains(other)) _choice('Autre : $other', true, round),
      ];
    case QuestionType.scale:
      final min = (q.min ?? 1).toInt();
      final max = (q.max ?? 5).toInt();
      return [
        _numbers(min, max > min ? max : min + 1, (i) => answer?.value == i),
        if (q.labels != null && q.labels!.isNotEmpty)
          _small(
            q.labels!.entries.map((e) => '${e.key} = ${e.value}').join('   '),
          ),
      ];
    case QuestionType.rating:
      final max = (q.max ?? 5).toInt().clamp(2, 10);
      final value = answer?.value is int ? answer!.value as int : 0;
      return [
        _numbers(1, max, (i) => i <= value),
        _small(value == 0 ? 'Non noté' : '$value / $max'),
      ];
    case QuestionType.ranking:
      return [
        if (answer is RankingAnswer)
          for (var i = 0; i < answer.sortedOptions.length; i++)
            _box('${i + 1}. ${answer.sortedOptions[i]}')
        else
          _box(''),
      ];
    case QuestionType.likert:
      return [_likert(q, answer is LikertAnswer ? answer.value : const {})];
    case QuestionType.table:
      return [_table(q, answer is TableAnswer ? answer.value : const [])];
    case QuestionType.text:
    case QuestionType.number:
    case QuestionType.date:
      return [_long(Scoring.format(q, answer))];
  }
}

pw.Widget _numbers(int min, int max, bool Function(int) selected) => pw.Wrap(
  spacing: 4,
  runSpacing: 4,
  children: [
    for (var i = min; i <= max; i++)
      pw.Container(
        width: 24,
        height: 20,
        alignment: pw.Alignment.center,
        decoration: pw.BoxDecoration(
          color: selected(i) ? _primary : null,
          border: pw.Border.all(color: _line),
        ),
        child: pw.Text(
          '$i',
          style: pw.TextStyle(
            color: selected(i) ? PdfColors.white : PdfColors.black,
          ),
        ),
      ),
  ],
);

pw.Widget _cellText(String text, {bool bold = false}) => pw.Padding(
  padding: const pw.EdgeInsets.all(4),
  child: pw.Text(
    text,
    style: pw.TextStyle(
      fontSize: 9,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    ),
  ),
);

pw.Widget _likert(Question q, Map<String, String> value) {
  final statements = cleanOptions(q.statements);
  final options = cleanOptions(q.options);
  if (statements.isEmpty || options.isEmpty) return _box('');
  return pw.Table(
    border: pw.TableBorder.all(color: _line, width: 0.5),
    defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
    defaultColumnWidth: const pw.FlexColumnWidth(),
    columnWidths: const {0: pw.FlexColumnWidth(2.5)},
    children: [
      pw.TableRow(
        repeat: true,
        decoration: const pw.BoxDecoration(color: PdfColors.blue50),
        children: [
          _cellText(''),
          for (final o in options) _cellText(o, bold: true),
        ],
      ),
      for (var i = 0; i < statements.length; i++)
        pw.TableRow(
          decoration: pw.BoxDecoration(color: i.isEven ? _stripe : null),
          children: [
            _cellText(statements[i]),
            for (final o in options)
              pw.Center(
                child: _mark(selected: value[statements[i]] == o, round: true),
              ),
          ],
        ),
    ],
  );
}

pw.Widget _table(Question q, List<Map<String, dynamic>> saved) {
  final columns = [
    for (final c in q.columns ?? const <TableColumn>[])
      if (c.name.trim().isNotEmpty) c,
  ];
  if (columns.isEmpty) return _box('');
  final fixed = Scoring.fixedRows(q);
  // Lignes préremplies, puis les lignes ajoutées et réellement saisies.
  final rows = <Map<String, dynamic>>[
    for (var i = 0; i < fixed.length; i++)
      {if (i < saved.length) ...saved[i], ...fixed[i]},
    for (var i = fixed.length; i < saved.length; i++)
      if (Scoring.rowTouched(q, i, saved[i])) saved[i],
  ];
  if (rows.isEmpty) rows.add({});

  String text(Object? v) => switch (v) {
    null => '',
    bool b => b ? 'Oui' : 'Non',
    num n => Scoring.formatNumber(n),
    List l => l.join(', '),
    _ => '$v',
  };

  return pw.Table(
    border: pw.TableBorder.all(color: _line, width: 0.5),
    defaultColumnWidth: const pw.FlexColumnWidth(),
    children: [
      pw.TableRow(
        repeat: true,
        decoration: const pw.BoxDecoration(color: PdfColors.blue50),
        children: [for (final c in columns) _cellText(c.name, bold: true)],
      ),
      for (final row in rows)
        pw.TableRow(
          children: [for (final c in columns) _cellText(text(row[c.name]))],
        ),
    ],
  );
}

List<pw.Widget> _evaluation(Question q, UserAssessment a) {
  final score = Scoring.questionScore(q, a);
  final comment = a.comments[q.id];
  return [
    if (score.max > 0 || score.pending > 0)
      pw.Padding(
        padding: const pw.EdgeInsets.only(top: 4),
        child: pw.Text(
          score.pending > 0
              ? 'Note : à noter'
              : 'Note : ${Scoring.formatNumber(score.earned)} / '
                    '${Scoring.formatNumber(score.max)}',
          style: pw.TextStyle(color: _primary, fontWeight: pw.FontWeight.bold),
        ),
      ),
    if (comment != null)
      pw.Text(
        'Commentaire : $comment',
        overflow: pw.TextOverflow.span,
        style: pw.TextStyle(fontStyle: pw.FontStyle.italic),
      ),
  ];
}
