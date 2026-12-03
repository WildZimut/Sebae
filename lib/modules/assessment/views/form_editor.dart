import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../models/assessment_template.dart';
import '../models/question.dart';
import '../models/question_type.dart';
import '../models/section.dart';
import '../services/assessment_template_service.dart';
import '../services/scoring_service.dart';
import 'form_fill.dart';
import 'question_editor_card.dart';

/// Éditeur de formulaire sur une seule page, avec enregistrement automatique.
class FormEditorScreen extends StatefulWidget {
  final String templateId;

  const FormEditorScreen({super.key, required this.templateId});

  @override
  State<FormEditorScreen> createState() => _FormEditorScreenState();
}

class _FormEditorScreenState extends State<FormEditorScreen> {
  late final AssessmentTemplateService _service;
  late AssessmentTemplate _template;
  String? _openId;

  /// Sections réduites : un réglage d'affichage, non enregistré.
  final Set<String> _collapsed = {};
  Timer? _saveTimer;
  bool _dirty = false;

  List<FormSection> get _sections => _template.structure.themes;

  @override
  void initState() {
    super.initState();
    _service = context.read<AssessmentTemplateService>();
    _template = _service.getTemplate(widget.templateId)!;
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
    _service.save(_template);
  }

  void _apply(AssessmentTemplate next) {
    setState(() => _template = next);
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), _flush);
  }

  void _setSections(List<FormSection> sections) => _apply(
    _template.copyWith(
      structure: _template.structure.copyWith(themes: sections),
    ),
  );

  void _setSection(int s, FormSection section) =>
      _setSections([..._sections]..[s] = section);

  void _setQuestions(int s, List<Question> questions) =>
      _setSection(s, _sections[s].copyWith(questions: questions));

  void _moveSection(int from, int to) {
    final next = [..._sections];
    next.insert(to, next.removeAt(from));
    _setSections(next);
  }

  void _moveQuestion(int s, int from, int to) {
    final next = [..._sections[s].questions];
    next.insert(to, next.removeAt(from));
    _setQuestions(s, next);
  }

  void _addQuestion(int s, QuestionType type) {
    final question = Question.blank(
      type,
      order: _sections[s].questions.length + 1,
    );
    _openId = question.id;
    _setQuestions(s, [..._sections[s].questions, question]);
  }

  /// Suppression avec possibilité d'annuler.
  void _remove(String label, VoidCallback remove) {
    final before = _template;
    remove();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$label supprimée'),
          persist: false,
          action: SnackBarAction(
            label: 'Annuler',
            onPressed: () {
              if (mounted) _apply(before);
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surfaceContainerLow,
      appBar: AppBar(
        title: Text(_template.name),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.visibility),
            label: const Text('Aperçu'),
            onPressed: () {
              _flush();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      FormFillScreen(template: _template, preview: true),
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(),
                if (_sections.length > 1) _collapseAll(),
                for (var s = 0; s < _sections.length; s++) ..._section(s),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.splitscreen),
                  label: const Text('Ajouter une section'),
                  onPressed: () => _setSections([
                    ..._sections,
                    FormSection(title: 'Section ${_sections.length + 1}'),
                  ]),
                ),
                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _collapseAll() {
    final all = _sections.every((s) => _collapsed.contains(s.id));
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton.icon(
        icon: Icon(all ? Icons.unfold_more : Icons.unfold_less),
        label: Text(
          all ? 'Afficher toutes les sections' : 'Réduire toutes les sections',
        ),
        onPressed: () => setState(() {
          if (all) {
            _collapsed.clear();
          } else {
            _collapsed.addAll(_sections.map((s) => s.id));
          }
        }),
      ),
    );
  }

  Widget _header() => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          TextFormField(
            initialValue: _template.name,
            style: Theme.of(context).textTheme.headlineSmall,
            decoration: const InputDecoration(
              labelText: 'Titre du formulaire',
            ),
            onChanged: (v) => _apply(
              _template.copyWith(
                name: v,
                structure: _template.structure.copyWith(title: v),
              ),
            ),
          ),
          TextFormField(
            initialValue: _template.description,
            maxLines: null,
            decoration: const InputDecoration(labelText: 'Description'),
            onChanged: (v) => _apply(
              _template.copyWith(
                description: v,
                structure: _template.structure.copyWith(description: v),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  List<Widget> _section(int s) {
    final section = _sections[s];
    final collapsed = _collapsed.contains(section.id);
    final count = section.questions.length;
    var number = 0;
    for (var i = 0; i < s; i++) {
      number += _sections[i].questions.length;
    }
    return [
      Card(
        key: ValueKey('section-${section.id}'),
        color: Theme.of(context).colorScheme.primaryContainer,
        margin: const EdgeInsets.only(top: 20, bottom: 4),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              IconButton(
                tooltip: collapsed
                    ? 'Afficher la section'
                    : 'Réduire la section',
                icon: Icon(collapsed ? Icons.chevron_right : Icons.expand_more),
                onPressed: () => setState(() {
                  if (!_collapsed.remove(section.id)) {
                    _collapsed.add(section.id);
                  }
                }),
              ),
              Expanded(
                child: Column(
                  children: [
                    TextFormField(
                      initialValue: section.title,
                      decoration: InputDecoration(
                        labelText: collapsed
                            ? 'Section ${s + 1} · $count '
                                  'question${count > 1 ? 's' : ''}'
                            : 'Section ${s + 1}',
                      ),
                      onChanged: (v) =>
                          _setSection(s, _sections[s].copyWith(title: v)),
                    ),
                    if (!collapsed)
                      TextFormField(
                        initialValue: section.description,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                        ),
                        onChanged: (v) => _setSection(
                          s,
                          _sections[s].copyWith(description: v),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Monter la section',
                icon: const Icon(Icons.arrow_upward),
                onPressed: s == 0 ? null : () => _moveSection(s, s - 1),
              ),
              IconButton(
                tooltip: 'Descendre la section',
                icon: const Icon(Icons.arrow_downward),
                onPressed: s == _sections.length - 1
                    ? null
                    : () => _moveSection(s, s + 1),
              ),
              IconButton(
                tooltip: 'Supprimer la section',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _remove(
                  'Section',
                  () => _setSections([..._sections]..removeAt(s)),
                ),
              ),
            ],
          ),
        ),
      ),
      if (!collapsed)
        for (var i = 0; i < section.questions.length; i++)
          _question(s, i, number + i + 1),
      if (!collapsed) Align(
        alignment: Alignment.centerLeft,
        child: PopupMenuButton<QuestionType>(
          tooltip: 'Ajouter une question',
          onSelected: (type) => _addQuestion(s, type),
          itemBuilder: (_) => [
            for (final t in editableTypes)
              PopupMenuItem(value: t, child: Text(t.label)),
          ],
          child: const Padding(
            padding: EdgeInsets.all(12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_circle),
                SizedBox(width: 8),
                Text('Ajouter une question'),
              ],
            ),
          ),
        ),
      ),
    ];
  }

  Widget _question(int s, int i, int number) {
    final questions = _sections[s].questions;
    final q = questions[i];
    final open = _openId == q.id;
    // Seules les questions précédentes peuvent conditionner celle-ci.
    final previous = [
      for (var k = 0; k < s; k++) ..._sections[k].questions,
      ...questions.take(i),
    ];
    final title = q.text.trim().isEmpty ? '(sans titre)' : q.text;

    return Card(
      key: ValueKey(q.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            title: Text('$number. $title${q.required ? ' *' : ''}'),
            subtitle: Text(
              [
                q.type.label,
                if (q.points > 0) '${Scoring.formatNumber(q.points)} pt',
                if (q.showIfQuestionId != null) 'conditionnelle',
              ].join(' · '),
            ),
            onTap: () => setState(() => _openId = open ? null : q.id),
            trailing: Wrap(
              children: [
                IconButton(
                  tooltip: 'Monter',
                  icon: const Icon(Icons.arrow_upward, size: 18),
                  onPressed: i == 0 ? null : () => _moveQuestion(s, i, i - 1),
                ),
                IconButton(
                  tooltip: 'Descendre',
                  icon: const Icon(Icons.arrow_downward, size: 18),
                  onPressed: i == questions.length - 1
                      ? null
                      : () => _moveQuestion(s, i, i + 1),
                ),
                IconButton(
                  tooltip: 'Dupliquer',
                  icon: const Icon(Icons.copy, size: 18),
                  onPressed: () => _setQuestions(
                    s,
                    [...questions]
                      ..insert(i + 1, q.update({'id': const Uuid().v4()})),
                  ),
                ),
                IconButton(
                  tooltip: 'Supprimer',
                  icon: const Icon(Icons.delete_outline, size: 18),
                  onPressed: () => _remove(
                    'Question',
                    () => _setQuestions(s, [...questions]..removeAt(i)),
                  ),
                ),
              ],
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: QuestionEditorForm(
                key: ValueKey('editor-${q.id}'),
                question: q,
                conditionSources: previous,
                onChanged: (next) =>
                    _setQuestions(s, [..._sections[s].questions]..[i] = next),
              ),
            ),
        ],
      ),
    );
  }
}
