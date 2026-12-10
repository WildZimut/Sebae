import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../assessment_module.dart';
import '../models/assessment_template.dart';
import '../models/question_type.dart';
import '../models/user_assessment.dart';
import '../services/assessment_template_service.dart';
import '../services/scoring_service.dart';
import '../services/user_assessment_service.dart';
import 'file_actions.dart';
import 'form_editor.dart';
import 'form_fill.dart';
import 'report_tab.dart';
import 'response_pdf.dart';
import 'review_screen.dart';
import 'summary_tab.dart';
import 'word_form_export.dart';

/// Accueil du module : formulaires, réponses et synthèse.
class AssessmentHome extends StatelessWidget {
  const AssessmentHome({super.key});

  @override
  Widget build(BuildContext context) => const DefaultTabController(
    length: 4,
    child: _HomeScaffold(),
  );
}

class _HomeScaffold extends StatelessWidget {
  const _HomeScaffold();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(AssessmentModule.title),
      bottom: const TabBar(
        tabs: [
          Tab(text: 'Formulaires'),
          Tab(text: 'Réponses'),
          Tab(text: 'Synthèse'),
          Tab(text: 'Rapport'),
        ],
      ),
    ),
    body: const TabBarView(
      children: [_FormsTab(), _ResponsesTab(), SummaryTab(), ReportTab()],
    ),
  );
}

void _open(BuildContext context, Widget screen) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => screen));

Future<bool> _confirm(BuildContext context, String message) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    ) ??
    false;

class _FormsTab extends StatelessWidget {
  const _FormsTab();

  @override
  Widget build(BuildContext context) {
    final service = context.watch<AssessmentTemplateService>();
    final responses = context.watch<UserAssessmentService>().all;
    final templates = service.templates;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Nouveau formulaire'),
              onPressed: () async {
                final template = await service.create('Nouveau formulaire');
                if (context.mounted) {
                  _open(context, FormEditorScreen(templateId: template.id));
                }
              },
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.upload_file),
              label: const Text('Importer (JSON)'),
              onPressed: () => _import(context, service),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final t in templates)
          Card(
            key: ValueKey(t.id),
            child: ListTile(
              leading: Icon(
                service.defaultTemplateId == t.id
                    ? Icons.star
                    : Icons.description_outlined,
              ),
              title: Text(t.name),
              subtitle: Text(
                '${t.structure.themes.length} sections · '
                '${t.structure.allQuestions.length} questions · '
                '${responses.where((r) => r.templateId == t.id && !r.isDraft).length} réponses',
              ),
              onTap: () => _open(context, FormEditorScreen(templateId: t.id)),
              trailing: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.tonalIcon(
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Faire répondre'),
                    onPressed: t.structure.allQuestions.isEmpty
                        ? null
                        : () => _open(context, FormFillScreen(template: t)),
                  ),
                  _menu(context, service, t),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _menu(
    BuildContext context,
    AssessmentTemplateService service,
    AssessmentTemplate t,
  ) => PopupMenuButton<String>(
    onSelected: (action) async {
      switch (action) {
        case 'edit':
          _open(context, FormEditorScreen(templateId: t.id));
        case 'preview':
          _open(context, FormFillScreen(template: t, preview: true));
        case 'duplicate':
          await service.duplicate(t);
        case 'default':
          await service.setDefault(t.id);
        case 'word':
          await exportWordForm(context, t.structure, templateId: t.id);
        case 'export':
          await saveTextFile(
            context,
            fileName: t.name,
            extension: 'json',
            mimeType: 'application/json',
            content: service.exportJson(t),
          );
        case 'delete':
          final responses = context.read<UserAssessmentService>();
          if (await _confirm(
            context,
            'Supprimer « ${t.name} » ? Les réponses reçues sont conservées.',
          )) {
            await responses.deleteTemplate(t.id);
          }
      }
    },
    itemBuilder: (_) => const [
      PopupMenuItem(value: 'edit', child: Text('Modifier')),
      PopupMenuItem(value: 'preview', child: Text('Aperçu')),
      PopupMenuItem(value: 'duplicate', child: Text('Dupliquer')),
      PopupMenuItem(value: 'default', child: Text('Définir par défaut')),
      PopupMenuItem(value: 'word', child: Text('Exporter en Word (à remplir)')),
      PopupMenuItem(value: 'export', child: Text('Exporter (JSON)')),
      PopupMenuItem(value: 'delete', child: Text('Supprimer')),
    ],
  );

  Future<void> _import(
    BuildContext context,
    AssessmentTemplateService service,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final source = await pickJsonFile();
      if (source == null) return;
      final template = await service.importJson(source);
      messenger.showSnackBar(
        SnackBar(content: Text('« ${template.name} » importé.')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Import impossible : $e')));
    }
  }
}

class _ResponsesTab extends StatelessWidget {
  const _ResponsesTab();

  @override
  Widget build(BuildContext context) {
    final service = context.watch<UserAssessmentService>();
    final responses = service.all;
    final empty = [
      for (final r in responses)
        if (r.isDraft && r.answers.isEmpty) r,
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.upload_file),
            label: const Text('Importer un Word complété'),
            onPressed: () async {
              final imported = await importWordForm(context);
              if (imported != null && context.mounted) {
                _open(context, FormFillScreen(existing: imported));
              }
            },
          ),
        ),
        if (responses.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Aucune réponse pour le moment.')),
          ),
        if (empty.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.cleaning_services),
              label: Text('Supprimer les brouillons vides (${empty.length})'),
              onPressed: () async {
                if (await _confirm(
                  context,
                  'Supprimer ${empty.length} brouillons sans réponse ?',
                )) {
                  for (final r in empty) {
                    await service.delete(r);
                  }
                }
              },
            ),
          ),
        for (final r in responses) _tile(context, service, r),
      ],
    );
  }

  Widget _tile(
    BuildContext context,
    UserAssessmentService service,
    UserAssessment r,
  ) {
    final structure = service.structureFor(r);
    final name = r.ivName.isEmpty ? 'Sans nom' : r.ivName;
    return Card(
      key: ValueKey(r.assessmentId),
      child: ListTile(
        title: Text('$name — ${structure?.title ?? 'Formulaire introuvable'}'),
        subtitle: Text(
          [
            Scoring.formatDate(r.assessmentDate),
            r.status.label,
            '${r.answers.length} réponses',
            if (structure != null && !r.isDraft)
              scoreText(Scoring.total(structure, r)),
          ].join(' · '),
        ),
        onTap: () => _open(
          context,
          r.isDraft
              ? FormFillScreen(existing: r)
              : ReviewScreen(response: r),
        ),
        trailing: Wrap(
          children: [
            if (structure != null && !r.isDraft)
              IconButton(
                tooltip: 'Exporter en PDF',
                icon: const Icon(Icons.picture_as_pdf),
                onPressed: () => exportResponsePdf(context, structure, r),
              ),
            if (structure != null)
              IconButton(
                tooltip: 'Exporter en Word à compléter',
                icon: const Icon(Icons.description),
                onPressed: () => exportWordForm(context, structure, response: r),
              ),
            IconButton(
              tooltip: 'Modifier les réponses',
              icon: const Icon(Icons.edit_note),
              onPressed: () => _open(context, FormFillScreen(existing: r)),
            ),
            IconButton(
              tooltip: 'Supprimer',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await _confirm(
                  context,
                  'Supprimer définitivement la réponse de $name ?',
                )) {
                  await service.delete(r);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

