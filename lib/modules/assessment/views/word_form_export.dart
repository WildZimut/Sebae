import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/assessment_structure.dart';
import '../models/user_assessment.dart';
import '../services/assessment_template_service.dart';
import '../services/scoring_service.dart';
import '../services/user_assessment_service.dart';
import '../services/word_form_builder.dart';
import '../services/word_form_reader.dart';
import 'file_actions.dart';

/// Enregistre un formulaire Word à compléter (cases à cocher, listes, dates et
/// zones de texte). Avec [response], les réponses déjà saisies sont reprises :
/// le commercial peut ainsi terminer l'évaluation de son côté.
Future<void> exportWordForm(
  BuildContext context,
  AssessmentStructure structure, {
  UserAssessment? response,
  String templateId = '',
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final bytes = WordFormBuilder(
      structure,
      response: response,
      templateId: templateId,
    ).build();
    if (!context.mounted) return;
    final name = response == null || response.ivName.trim().isEmpty
        ? structure.title
        : '${structure.title} - ${response.ivName.trim()}';
    final date = response == null
        ? ''
        : ' ${Scoring.formatDate(response.assessmentDate).replaceAll('/', '-')}';
    await saveBytesFile(
      context,
      fileName: '${name.isEmpty ? 'Evaluation' : name}$date',
      extension: 'docx',
      mimeType:
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      bytes: bytes,
    );
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Export impossible : $e')));
  }
}

/// Importe un formulaire Word complété et enregistre la réponse. Retourne la
/// réponse (brouillon neuf, ou réponse existante mise à jour) pour que
/// l'appelant l'ouvre et la fasse vérifier, ou `null` si rien n'est importé.
Future<UserAssessment?> importWordForm(BuildContext context) async {
  final responses = context.read<UserAssessmentService>();
  final templates = context.read<AssessmentTemplateService>();
  final messenger = ScaffoldMessenger.of(context);
  try {
    final bytes = await pickDocxBytes();
    if (bytes == null) return null;

    final meta = WordFormReader.readMeta(bytes);
    final existing = responses.get(meta.assessmentId);
    final structure = existing != null
        ? responses.structureFor(existing)
        : templates.getTemplate(meta.templateId)?.structure;
    if (structure == null) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Formulaire introuvable : importez d’abord le formulaire (JSON) '
            'qui a servi à créer ce document.',
          ),
        ),
      );
      return null;
    }

    if (existing != null) {
      if (!context.mounted) return null;
      final replace = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          content: Text(
            'Ce document correspond à une réponse déjà enregistrée'
            '${existing.ivName.isEmpty ? '' : ' (${existing.ivName})'}. '
            'Ses réponses seront mises à jour avec celles du document.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Mettre à jour'),
            ),
          ],
        ),
      );
      if (replace != true) return null;
    }

    final result = WordFormReader.read(
      bytes,
      structure,
      templateId: meta.templateId,
      into: existing,
    );
    if (result.answered == 0) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Aucune réponse trouvée dans ce document.')),
      );
      return null;
    }
    await responses.save(result.response);

    if (result.warnings.isNotEmpty && context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('À vérifier'),
          content: SingleChildScrollView(
            child: Text(result.warnings.join('\n\n')),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
    return result.response;
  } on FormatException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Import impossible : $e')));
  }
  return null;
}
