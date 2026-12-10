import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/assessment_template.dart';
import '../services/assessment_template_service.dart';
import '../services/report_service.dart';
import '../services/scoring_service.dart';
import '../services/user_assessment_service.dart';
import '../services/word_export_service.dart';
import 'file_actions.dart';
import 'report_pdf.dart';
import 'report_style.dart';

Color _color(int rgb) => Color(0xFF000000 | rgb);

/// Rapport de synthèse de tous les commerciaux pour un formulaire.
class ReportTab extends StatefulWidget {
  const ReportTab({super.key});

  @override
  State<ReportTab> createState() => _ReportTabState();
}

class _ReportTabState extends State<ReportTab> {
  String? _templateId;

  Future<void> _export(Report report) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await buildReportPdf(report, DateTime.now());
      if (!mounted) return;
      await saveBytesFile(
        context,
        fileName: 'Rapport de synthese ${report.title}',
        extension: 'pdf',
        mimeType: 'application/pdf',
        bytes: bytes,
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export impossible : $e')));
    }
  }

  Future<void> _exportWord(Report report) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await AssessmentWordExportService.exportAndOpen('Rapport_${report.title}');
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Export Word démarré...')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Échec de l\'export Word: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final templates = context.watch<AssessmentTemplateService>();
    final service = context.watch<UserAssessmentService>();
    final AssessmentTemplate? template =
        templates.getTemplate(
          _templateId ?? templates.defaultTemplateId ?? '',
        ) ??
        templates.templates.firstOrNull;
    if (template == null) {
      return const Center(child: Text('Aucun formulaire.'));
    }
    final responses = Reports.latestSent(template.id, service.all);
    final report = Reports.build(template.structure, responses);
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DropdownButton<String>(
                    value: template.id,
                    items: [
                      for (final t in templates.templates)
                        DropdownMenuItem(value: t.id, child: Text(t.name)),
                    ],
                    onChanged: (v) => setState(() => _templateId = v),
                  ),
                  FilledButton.icon(
                    icon: const Icon(Icons.picture_as_pdf),
                    label: const Text('Exporter le rapport (PDF)'),
                    onPressed: responses.isEmpty
                        ? null
                        : () => _export(report),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.description),
                    label: const Text('Exporter en Word'),
                    onPressed: responses.isEmpty
                        ? null
                        : () => _exportWord(report),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (responses.isEmpty)
                const Text('Aucune réponse envoyée pour ce formulaire.')
              else
                ..._content(theme, report),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(ThemeData theme, Report report) => [
    _card(theme, 'Participation', [
      Text(
        '${report.respondents.length} IV · dernière réponse envoyée de '
        'chacun, au ${Scoring.formatDate(DateTime.now())}',
      ),
      Text(report.respondents.join(', ')),
    ]),
    if (report.highlights.isNotEmpty)
      _card(theme, 'Tendances clés', [
        for (final line in report.highlights) Text('• $line'),
      ]),
    if (report.sectionScores != null)
      _card(theme, 'Score moyen par section', [
        ReportChartView(report.sectionScores!),
      ]),
    for (final section in report.sections) ...[
      Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 4),
        child: Text(section.title, style: theme.textTheme.titleLarge),
      ),
      for (final question in section.questions)
        _card(theme, question.title, [
          Text(
            question.answered == 0
                ? 'Aucune réponse'
                : '${question.answered} réponse(s)',
            style: theme.textTheme.bodySmall,
          ),
          for (final chart in question.charts) ...[
            const SizedBox(height: 12),
            ReportChartView(chart),
          ],
        ]),
    ],
  ];

  Widget _card(ThemeData theme, String title, List<Widget> children) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          ...children,
        ],
      ),
    ),
  );
}

/// Dessine un élément du rapport.
class ReportChartView extends StatelessWidget {
  final ReportChart chart;

  const ReportChartView(this.chart, {super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (chart.title != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            chart.title!,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      switch (chart) {
        final ReportBars c => _bars(c),
        final ReportColumns c => _columns(c),
        final ReportStacked c => _stacked(c),
        final ReportHeatmap c => _heatmap(context, c),
        final ReportTable c => _table(context, c),
      },
    ],
  );

  Widget _bars(ReportBars c) => Column(
    children: [
      for (final v in c.values)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Expanded(flex: 3, child: Text(v.label)),
              const SizedBox(width: 8),
              Expanded(
                flex: 5,
                child: Tooltip(
                  message: '${v.label} : ${v.display}',
                  child: Container(
                    height: 16,
                    color: _color(trackColor),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: c.max <= 0
                          ? 0
                          : (v.value / c.max).clamp(0, 1).toDouble(),
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: _color(barColor),
                          borderRadius: const BorderRadius.horizontal(
                            right: Radius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(width: 90, child: Text(v.display)),
            ],
          ),
        ),
    ],
  );

  Widget _columns(ReportColumns c) {
    final max = c.values.fold<double>(1, (m, v) => v.value > m ? v.value : m);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final v in c.values)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Tooltip(
                message: 'Note ${v.label} : ${v.display} réponse(s)',
                child: Column(
                  children: [
                    Text(v.display),
                    Container(
                      width: 32,
                      height: 2 + 90 * v.value / max,
                      decoration: BoxDecoration(
                        color: _color(barColor),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ),
                    Text(v.label),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _stacked(ReportStacked c) {
    Color colorOf(int i) => _color(
      categoryColor(i, c.categories.length, ordered: c.ordered),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          children: [
            for (var i = 0; i < c.categories.length; i++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 12, height: 12, color: colorOf(i)),
                  const SizedBox(width: 4),
                  Text(c.categories[i]),
                ],
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (final (label, counts) in c.rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Expanded(flex: 3, child: Text(label)),
                const SizedBox(width: 8),
                Expanded(
                  flex: 6,
                  child: SizedBox(
                    height: 22,
                    child: counts.every((n) => n == 0)
                        ? const Text('—')
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < counts.length; i++)
                                if (counts[i] > 0)
                                  Expanded(
                                    flex: counts[i],
                                    child: Tooltip(
                                      message:
                                          '${c.categories[i]} : ${counts[i]}',
                                      child: Container(
                                        margin: const EdgeInsets.only(right: 2),
                                        color: colorOf(i),
                                        alignment: Alignment.center,
                                        // Étiquette lisible sur toute teinte.
                                        child: Container(
                                          color: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 3,
                                          ),
                                          child: Text(
                                            '${counts[i]}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Colors.black,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _heatmap(BuildContext context, ReportHeatmap c) {
    Widget cell(double? v) {
      if (v == null) {
        return const SizedBox(height: 32, child: Center(child: Text('—')));
      }
      final (color, dark) = heatColor(v, c.min, c.max);
      return Container(
        height: 32,
        margin: const EdgeInsets.all(1),
        color: _color(color),
        alignment: Alignment.center,
        child: Text(
          v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1),
          style: TextStyle(color: dark ? Colors.white : Colors.black),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const FixedColumnWidth(90),
        columnWidths: const {0: FixedColumnWidth(200)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            children: [
              const SizedBox.shrink(),
              for (final name in c.columns)
                Padding(
                  padding: const EdgeInsets.all(4),
                  child: Text(name, textAlign: TextAlign.center),
                ),
            ],
          ),
          for (final (label, values) in c.rows)
            TableRow(children: [Text(label), for (final v in values) cell(v)]),
        ],
      ),
    );
  }

  Widget _table(BuildContext context, ReportTable c) => Table(
    border: TableBorder.all(
      color: Theme.of(context).colorScheme.outlineVariant,
    ),
    columnWidths: const {0: FixedColumnWidth(140)},
    children: [
      for (var r = -1; r < c.rows.length; r++)
        TableRow(
          children: [
            for (final text in r < 0 ? c.columns : c.rows[r])
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  text,
                  style: r < 0
                      ? const TextStyle(fontWeight: FontWeight.bold)
                      : null,
                ),
              ),
          ],
        ),
    ],
  );
}
