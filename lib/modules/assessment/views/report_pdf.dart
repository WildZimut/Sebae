import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../services/report_service.dart';
import '../services/scoring_service.dart';
import 'report_style.dart';
import 'response_pdf.dart' show pdfTheme;

/// Nombre de commerciaux par bloc d'une carte de chaleur (largeur A4).
const _heatColumns = 8;

PdfColor _color(int rgb) => PdfColor.fromInt(0xFF000000 | rgb);

/// Version PDF du rapport de synthèse.
Future<Uint8List> buildReportPdf(Report report, DateTime date) async {
  final theme = await pdfTheme();
  final document = pw.Document();
  document.addPage(
    pw.MultiPage(
      theme: theme,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      maxPages: 500,
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Page ${context.pageNumber} / ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
      ),
      build: (_) => [
        pw.Text(
          'Rapport de synthèse',
          style: pw.TextStyle(
            fontSize: 20,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blue800,
          ),
        ),
        pw.Text(report.title, style: const pw.TextStyle(fontSize: 14)),
        pw.SizedBox(height: 6),
        pw.Text(
          '${report.respondents.length} IV · ${Scoring.formatDate(date)} : '
          '${report.respondents.join(', ')}',
        ),
        if (report.highlights.isNotEmpty) ...[
          _heading('Tendances clés'),
          for (final line in report.highlights)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Text('• $line'),
            ),
        ],
        if (report.sectionScores != null) ...[
          _heading('Score moyen par section'),
          ..._chart(report.sectionScores!),
        ],
        for (final section in report.sections) ...[
          _heading(section.title),
          for (final question in section.questions) ...[
            pw.NewPage(freeSpace: 110),
            pw.SizedBox(height: 10),
            pw.Text(
              question.title,
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(
              question.answered == 0
                  ? 'Aucune réponse'
                  : '${question.answered} réponse(s)',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
            for (final chart in question.charts) ...[
              pw.SizedBox(height: 6),
              ..._chart(chart),
            ],
          ],
        ],
      ],
    ),
  );
  return document.save();
}

pw.Widget _heading(String text) => pw.Container(
  width: double.infinity,
  margin: const pw.EdgeInsets.only(top: 14, bottom: 6),
  padding: const pw.EdgeInsets.all(7),
  color: PdfColors.blue800,
  child: pw.Text(
    text,
    style: pw.TextStyle(
      color: PdfColors.white,
      fontSize: 12,
      fontWeight: pw.FontWeight.bold,
    ),
  ),
);

pw.Widget _text(String text, {bool bold = false, PdfColor? color}) => pw.Text(
  text,
  style: pw.TextStyle(
    fontSize: 8.5,
    color: color,
    fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
  ),
);

/// Éléments placés directement dans la page, pour permettre les sauts.
List<pw.Widget> _chart(ReportChart chart) => [
  if (chart.title != null) _text(chart.title!, bold: true),
  ...switch (chart) {
    final ReportBars c => _bars(c),
    final ReportColumns c => [_columns(c)],
    final ReportStacked c => _stacked(c),
    final ReportHeatmap c => _heatmap(c),
    final ReportTable c => [_table(c)],
  },
];

List<pw.Widget> _bars(ReportBars c) => [
  for (final v in c.values)
    pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        children: [
          pw.SizedBox(width: 170, child: _text(v.label)),
          pw.SizedBox(width: 6),
          pw.Expanded(child: _bar(c.max <= 0 ? 0 : v.value / c.max)),
          pw.SizedBox(width: 6),
          pw.SizedBox(width: 65, child: _text(v.display)),
        ],
      ),
    ),
];

pw.Widget _bar(double ratio) {
  final filled = (ratio.clamp(0, 1) * 1000).round();
  return pw.Row(
    children: [
      if (filled > 0)
        pw.Expanded(
          flex: filled,
          child: pw.Container(height: 10, color: _color(barColor)),
        ),
      if (filled < 1000)
        pw.Expanded(
          flex: 1000 - filled,
          child: pw.Container(height: 10, color: _color(trackColor)),
        ),
    ],
  );
}

pw.Widget _columns(ReportColumns c) {
  final max = c.values.fold<double>(1, (m, v) => v.value > m ? v.value : m);
  return pw.Wrap(
    spacing: 6,
    runSpacing: 6,
    crossAxisAlignment: pw.WrapCrossAlignment.end,
    children: [
      for (final v in c.values)
        pw.Column(
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            _text(v.display),
            pw.Container(
              width: 26,
              height: 1 + 55 * v.value / max,
              color: _color(barColor),
            ),
            _text(v.label),
          ],
        ),
    ],
  );
}

List<pw.Widget> _stacked(ReportStacked c) {
  PdfColor colorOf(int i) =>
      _color(categoryColor(i, c.categories.length, ordered: c.ordered));
  return [
    pw.Wrap(
      spacing: 10,
      runSpacing: 3,
      children: [
        for (var i = 0; i < c.categories.length; i++)
          pw.Row(
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.Container(width: 8, height: 8, color: colorOf(i)),
              pw.SizedBox(width: 3),
              _text(c.categories[i]),
            ],
          ),
      ],
    ),
    for (final (label, counts) in c.rows)
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
          children: [
            pw.SizedBox(width: 170, child: _text(label)),
            pw.SizedBox(width: 6),
            pw.Expanded(
              child: counts.every((n) => n == 0)
                  ? _text('—')
                  : pw.Row(
                      children: [
                        for (var i = 0; i < counts.length; i++)
                          if (counts[i] > 0)
                            pw.Expanded(
                              flex: counts[i],
                              child: pw.Container(
                                height: 14,
                                margin: const pw.EdgeInsets.only(right: 1.5),
                                color: colorOf(i),
                                alignment: pw.Alignment.center,
                                // Étiquette lisible sur toute teinte.
                                child: pw.Container(
                                  color: PdfColors.white,
                                  padding: const pw.EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  child: _text('${counts[i]}'),
                                ),
                              ),
                            ),
                      ],
                    ),
            ),
          ],
        ),
      ),
  ];
}

/// Découpe la carte en blocs ; la dernière colonne (moyenne) est répétée.
List<pw.Widget> _heatmap(ReportHeatmap c) {
  final people = c.columns.length - 1;
  final blocks = <pw.Widget>[];
  for (var start = 0; start < people; start += _heatColumns) {
    final indexes = [
      for (var i = start; i < people && i < start + _heatColumns; i++) i,
      people,
    ];
    pw.Widget cell(double? v) {
      if (v == null) {
        return pw.Container(
          height: 18,
          alignment: pw.Alignment.center,
          child: _text('—'),
        );
      }
      final (color, dark) = heatColor(v, c.min, c.max);
      return pw.Container(
        height: 18,
        color: _color(color),
        alignment: pw.Alignment.center,
        child: _text(
          v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1),
          color: dark ? PdfColors.white : PdfColors.black,
        ),
      );
    }

    blocks.add(
      pw.Table(
        border: pw.TableBorder.all(color: PdfColors.white, width: 1),
        defaultColumnWidth: const pw.FlexColumnWidth(),
        columnWidths: const {0: pw.FlexColumnWidth(3)},
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
        children: [
          pw.TableRow(
            repeat: true,
            children: [
              _text(''),
              for (final i in indexes)
                pw.Center(child: _text(c.columns[i], bold: true)),
            ],
          ),
          for (final (label, values) in c.rows)
            pw.TableRow(
              children: [
                _text(label),
                for (final i in indexes) cell(values[i]),
              ],
            ),
        ],
      ),
    );
    blocks.add(pw.SizedBox(height: 6));
  }
  return blocks;
}

pw.Widget _table(ReportTable c) {
  // Une cellule ne peut pas se poursuivre sur la page suivante.
  String short(String s) => s.length > 900 ? '${s.substring(0, 900)}…' : s;
  pw.Widget cell(String s, {bool bold = false}) => pw.Padding(
    padding: const pw.EdgeInsets.all(3),
    child: _text(short(s), bold: bold),
  );
  return pw.Table(
    border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
    defaultColumnWidth: const pw.FlexColumnWidth(),
    columnWidths: const {0: pw.FixedColumnWidth(90)},
    children: [
      pw.TableRow(
        repeat: true,
        decoration: const pw.BoxDecoration(color: PdfColors.blue50),
        children: [for (final s in c.columns) cell(s, bold: true)],
      ),
      for (final row in c.rows)
        pw.TableRow(children: [for (final s in row) cell(s)]),
    ],
  );
}
