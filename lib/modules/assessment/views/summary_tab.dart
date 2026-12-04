import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/assessment_structure.dart';
import '../models/assessment_template.dart';
import '../models/section.dart';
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

  /// Récupère le nom du template pour une réponse
  String _getTemplateName(
    AssessmentTemplateService templates,
    UserAssessment response,
  ) {
    final template = templates.getTemplate(response.templateId);
    return template?.name ?? response.templateId;
  }

  /// Récupère toutes les sections de tous les templates des réponses
  List<FormSection> _getAllSections(
    AssessmentTemplateService templates,
    Map<String, UserAssessment> latest,
  ) {
    final allSections = <FormSection>{};
    for (final response in latest.values) {
      final template = templates.getTemplate(response.templateId);
      if (template != null) {
        for (final section in template.structure.themes) {
          allSections.add(section);
        }
      }
    }
    return allSections.toList();
  }

  @override
  Widget build(BuildContext context) {
    final templates = context.watch<AssessmentTemplateService>();
    final service = context.watch<UserAssessmentService>();
    
    // Si "Tout" est sélectionné, on ne filtre pas par template
    final AssessmentTemplate? template = _templateId == null
        ? null
        : templates.getTemplate(
            _templateId ?? templates.defaultTemplateId ?? '',
          ) ??
          templates.templates.firstOrNull;
    
    // Filtrer les réponses selon le template sélectionné (ou toutes si "Tout")
    final sent = [
      for (final r in service.all)
        if (!r.isDraft && (_templateId == null || r.templateId == template?.id)) r,
    ];
    
    // `all` est trié du plus récent au plus ancien.
    final latest = <String, UserAssessment>{};
    for (final r in sent) {
      latest.putIfAbsent(r.ivName, () => r);
    }
    final people = latest.keys.toList()..sort();
    
    // Déterminer les sections à afficher
    final List<FormSection> sectionsToDisplay;
    if (_templateId == null) {
      sectionsToDisplay = _getAllSections(templates, latest);
    } else if (template != null) {
      sectionsToDisplay = template.structure.themes;
    } else {
      sectionsToDisplay = [];
    }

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
            DropdownButton<String?>(
              value: _templateId,
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('Tout')),
                for (final t in templates.templates)
                  DropdownMenuItem<String?>(value: t.id, child: Text(t.name)),
              ],
              onChanged: (v) => setState(() => _templateId = v),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.table_view),
              label: const Text('Exporter les réponses (CSV)'),
              onPressed: sent.isEmpty
                  ? null
                  : () {
                      final exportStructure = _templateId == null
                          ? _getFirstStructure(templates, latest)
                          : template?.structure;
                      if (exportStructure == null) return;
                      saveTextFile(
                        context,
                        fileName: 'Reponses ${_templateId == null ? 'Tous' : template?.name ?? 'Assessment'}',
                        extension: 'csv',
                        mimeType: 'text/csv',
                        content: Scoring.answersCsv(exportStructure, sent),
                      );
                    },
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
                const DataColumn(label: Text('Modèle')),
                const DataColumn(label: Text('PDF')),
                const DataColumn(label: Text('Total')),
                for (final section in sectionsToDisplay)
                  DataColumn(
                    label: SizedBox(
                      width: 130,
                      child: Text(section.title, maxLines: 2),
                    ),
                  ),
              ],
              rows: [
                for (final name in people)
                  DataRow(
                    cells: [
                      DataCell(Text(name.isEmpty ? 'Sans nom' : name)),
                      DataCell(Text(_getTemplateName(templates, latest[name]!))),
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
                      for (final section in sectionsToDisplay)
                        DataCell(_cell(sectionScore(latest[name]!, section.id))),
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

  /// Récupère la première structure disponible pour l'export CSV
  AssessmentStructure? _getFirstStructure(
    AssessmentTemplateService templates,
    Map<String, UserAssessment> latest,
  ) {
    if (latest.isEmpty) return null;
    final firstResponse = latest.values.first;
    return templates.getTemplate(firstResponse.templateId)?.structure;
  }
}
