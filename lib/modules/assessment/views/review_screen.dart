import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/assessment_structure.dart';
import '../models/question.dart';
import '../models/question_type.dart';
import '../models/user_assessment.dart';
import '../services/scoring_service.dart';
import '../services/user_assessment_service.dart';
import 'response_pdf.dart';

String scoreText(Score score) {
  if (score.max == 0) {
    return score.pending > 0 ? '${score.pending} à noter' : '—';
  }
  final base =
      '${Scoring.formatNumber(score.earned)} / '
      '${Scoring.formatNumber(score.max)} (${score.percent!.round()} %)';
  return score.pending > 0 ? '$base · ${score.pending} à noter' : base;
}

/// Consultation des réponses d'un commercial et notation.
class ReviewScreen extends StatefulWidget {
  final UserAssessment response;

  const ReviewScreen({super.key, required this.response});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final UserAssessmentService _service;
  Timer? _saveTimer;
  bool _dirty = false;

  UserAssessment get a => widget.response;

  @override
  void initState() {
    super.initState();
    _service = context.read<UserAssessmentService>();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _flush();
    super.dispose();
  }

  void _flush() {
    if (!_dirty) return;
    _dirty = false;
    _service.save(a);
  }

  void _edit(VoidCallback change) {
    setState(change);
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 600), _flush);
  }

  @override
  Widget build(BuildContext context) {
    final structure = _service.structureFor(a);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${a.ivName.isEmpty ? 'Sans nom' : a.ivName} — '
          '${Scoring.formatDate(a.assessmentDate)}',
        ),
        actions: [
          if (structure != null)
            TextButton.icon(
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Exporter en PDF'),
              onPressed: () => exportResponsePdf(context, structure, a),
            ),
        ],
      ),
      body: structure == null
          ? const Center(child: Text('Formulaire introuvable.'))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _summary(structure),
                      for (final section in structure.themes) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 20, bottom: 4),
                          child: Text(
                            '${section.title} · ${scoreText(Scoring.bySection(structure, a)[section.id]!)}',
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                        for (final q in section.questions)
                          if (Scoring.isVisible(q, structure, a.answers))
                            _question(q),
                      ],
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _summary(AssessmentStructure structure) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Total : ${scoreText(Scoring.total(structure, a))}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          TextFormField(
            initialValue: a.notes,
            maxLines: null,
            decoration: const InputDecoration(
              labelText: 'Synthèse et plan d’actions',
            ),
            onChanged: (v) => _edit(() => a.notes = v),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: a.status == AssessmentStatus.reviewed
                ? const Chip(label: Text('Évaluée'))
                : FilledButton.icon(
                    icon: const Icon(Icons.check),
                    label: const Text('Marquer comme évaluée'),
                    onPressed: a.isDraft
                        ? null
                        : () => _edit(
                            () => a.status = AssessmentStatus.reviewed,
                          ),
                  ),
          ),
        ],
      ),
    ),
  );

  Widget _question(Question q) {
    final text = Scoring.format(q, a.answers[q.id]);
    final max = q.points > 0 ? q.points : Scoring.defaultManualMax;
    final auto = Scoring.autoScore(q, a.answers[q.id]);
    final manual = a.manualScores[q.id];
    return Card(
      key: ValueKey(q.id),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(q.text, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SelectableText(text.isEmpty ? 'Pas de réponse' : text),
            if (q.points > 0 && (q.correctAnswers?.isNotEmpty ?? false))
              Text(
                'Attendu : ${q.correctAnswers!.map((c) => q.type == QuestionType.boolean ? Scoring.boolLabel(q, c == 'true') : c).join(', ')}',
                style: const TextStyle(fontStyle: FontStyle.italic),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                SizedBox(
                  width: 180,
                  child: TextFormField(
                    initialValue: manual == null
                        ? ''
                        : Scoring.formatNumber(manual),
                    decoration: InputDecoration(
                      labelText: 'Note sur ${Scoring.formatNumber(max)}',
                      helperText: auto != null
                          ? 'Auto : ${Scoring.formatNumber(auto)}'
                          : q.points > 0
                          ? 'À noter'
                          : 'Facultative',
                    ),
                    onChanged: (v) => _edit(() {
                      final value = double.tryParse(
                        v.trim().replaceAll(',', '.'),
                      );
                      if (value == null) {
                        a.manualScores.remove(q.id);
                      } else {
                        a.manualScores[q.id] = value.clamp(0, max).toDouble();
                      }
                    }),
                  ),
                ),
                SizedBox(
                  width: 520,
                  child: TextFormField(
                    initialValue: a.comments[q.id] ?? '',
                    maxLines: null,
                    decoration: const InputDecoration(labelText: 'Commentaire'),
                    onChanged: (v) => _edit(() {
                      if (v.trim().isEmpty) {
                        a.comments.remove(q.id);
                      } else {
                        a.comments[q.id] = v;
                      }
                    }),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
