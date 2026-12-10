import 'package:flutter/material.dart';

import '../models/assessment_structure.dart';
import '../models/user_assessment.dart';
import '../services/scoring_service.dart';
import '../services/word_form_builder.dart';
import 'file_actions.dart';

/// Enregistre un formulaire Word à compléter (cases à cocher, listes, dates et
/// zones de texte). Avec [response], les réponses déjà saisies sont reprises :
/// le commercial peut ainsi terminer l'évaluation de son côté.
Future<void> exportWordForm(
  BuildContext context,
  AssessmentStructure structure, {
  UserAssessment? response,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final bytes = WordFormBuilder(structure, response: response).build();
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
