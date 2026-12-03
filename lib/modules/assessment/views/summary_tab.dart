import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/assessment_template.dart';
import '../models/user_assessment.dart';
import '../services/assessment_template_service.dart';
import '../services/scoring_service.dart';
import '../services/user_assessment_service.dart';
import 'file_actions.dart';
import 'response_pdf.dart';

/// Tableau commercial × section (dernière réponse envoyée de chacun).
class SummaryTab extends StatefulWidget {
  const SummaryTab({super.key});

  @override
  State<SummaryTab> createState() => _SummaryTabState();
}

class _SummaryTabState extends State<SummaryTab> {
  String? _templateId;

  static Widget _cell(Score score) {
    final percent = score.percent;
    if (percent == null) {
      return Text(score.pending > 0 ? 'à noter' : '—');
    }
    final color = percent >= 70
        ? Colors.green.shade100
        : percent >= 40
        ? Colors.orange.shade100
        : Colors.red.shade100;
    return Container(
      color: color,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Text(
        '${percent.round()} %${score.pending > 0 ? ' *' : ''}',
        style: const TextStyle(color: Colors.black),
      ),
    );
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
    final structure = template.structure;
    final sent = [
      for (final r in service.all)
        if (r.templateId == template.id && !r.isDraft) r,
    ];
    // `all` est trié du plus récent au plus ancien.
    final latest = <String, UserAssessment>{};
    for (final r in sent) {
      latest.putIfAbsent(r.ivName, () => r);
    }
    final people = latest.keys.toList()..sort();

    Score sectionScore(UserAssessment r, String sectionId) =>
        Scoring.bySection(service.structureFor(r)!, r)[sectionId] ??
        const Score();

    return ListView(
      padding: const EdgeInsets.all(16),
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
            OutlinedButton.icon(
              icon: const Icon(Icons.table_view),
              label: const Text('Exporter les réponses (CSV)'),
              onPressed: sent.isEmpty
                  ? null
                  : () => saveTextFile(
                      context,
                      fileName: 'Reponses ${template.name}',
                      extension: 'csv',
                      mimeType: 'text/csv',
                      content: Scoring.answersCsv(structure, sent),
                    ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (people.isEmpty)
          const Text('Aucune réponse envoyée pour ce formulaire.')
        else ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: [
                const DataColumn(label: Text('Commercial')),
                const DataColumn(label: Text('PDF')),
                const DataColumn(label: Text('Total')),
                for (final s in structure.themes)
                  DataColumn(
                    label: SizedBox(
                      width: 130,
                      child: Text(s.title, maxLines: 2),
                    ),
                  ),
              ],
              rows: [
                for (final name in people)
                  DataRow(
                    cells: [
                      DataCell(Text(name.isEmpty ? 'Sans nom' : name)),
                      DataCell(
                        IconButton(
                          tooltip: 'Exporter en PDF',
                          icon: const Icon(Icons.picture_as_pdf),
                          onPressed: () => exportResponsePdf(
                            context,
                            service.structureFor(latest[name]!)!,
                            latest[name]!,
                          ),
                        ),
                      ),
                      DataCell(
                        _cell(
                          Scoring.total(
                            service.structureFor(latest[name]!)!,
                            latest[name]!,
                          ),
                        ),
                      ),
                      for (final s in structure.themes)
                        DataCell(_cell(sectionScore(latest[name]!, s.id))),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Text('* des questions restent à noter.'),
        ],
      ],
    );
  }
}
