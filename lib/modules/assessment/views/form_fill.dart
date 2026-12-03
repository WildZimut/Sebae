import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';

import '../../../core/storage/box_names.dart';
import '../../../shared/models/iv.dart';
import '../models/assessment_structure.dart';
import '../models/assessment_template.dart';
import '../models/question.dart';
import '../models/question_type.dart';
import '../models/section.dart';
import '../models/user_assessment.dart';
import '../services/scoring_service.dart';
import '../services/user_assessment_service.dart';
import '../widgets/question_input.dart';

/// Remplissage d'un formulaire, une section par page.
///
/// En mode [preview], rien n'est enregistré.
class FormFillScreen extends StatefulWidget {
  final AssessmentTemplate? template;
  final UserAssessment? existing;
  final bool preview;

  const FormFillScreen({
    super.key,
    this.template,
    this.existing,
    this.preview = false,
  }) : assert(template != null || existing != null);

  @override
  State<FormFillScreen> createState() => _FormFillScreenState();
}

class _FormFillScreenState extends State<FormFillScreen> {
  late final UserAssessmentService? _service;
  late UserAssessment _response;
  AssessmentStructure? _structure;
  List<String> _ivNames = [];
  Map<String, String> _errors = {};
  final Map<String, GlobalKey> _keys = {};
  int _page = 0;
  int _generation = 0;
  bool _sent = false;
  bool _dirty = false;
  Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    _service = widget.preview ? null : context.read<UserAssessmentService>();
    _response = widget.existing ?? _newResponse();
    _structure = widget.existing == null
        ? widget.template!.structure
        : _service!.structureFor(widget.existing!);
    if (Hive.isBoxOpen(BoxNames.ivs)) {
      _ivNames = {
        for (final iv in Hive.box<Iv>(BoxNames.ivs).values)
          if (iv.active) iv.name,
      }.toList()..sort();
    }
  }

  UserAssessment _newResponse() => UserAssessment(
    userId: 'user_${DateTime.now().millisecondsSinceEpoch}',
    templateId: widget.template?.id ?? widget.existing!.templateId,
  );

  @override
  void dispose() {
    _saveTimer?.cancel();
    _flush();
    super.dispose();
  }

  /// Enregistrement différé : un brouillon n'est créé qu'à la première saisie.
  void _changed() {
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 600), _flush);
  }

  Future<void> _flush() async {
    if (!_dirty || _service == null) return;
    _dirty = false;
    await _service.save(_response);
  }

  List<Question> _visible(FormSection section) => [
    for (final q in section.questions)
      if (Scoring.isVisible(q, _structure!, _response.answers)) q,
  ];

  List<FormSection> get _pages => [
    for (final s in _structure!.themes)
      if (_visible(s).isNotEmpty) s,
  ];

  Map<String, String> _check(FormSection section) {
    final errors = <String, String>{};
    for (final q in _visible(section)) {
      final error = Scoring.validate(q, _response.answers[q.id]);
      if (error != null) errors[q.id] = error;
    }
    return errors;
  }

  void _showErrors(int page, Map<String, String> errors) {
    setState(() {
      _page = page;
      _errors = errors;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _keys[errors.keys.first]?.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 300),
        );
      }
    });
  }

  void _next() {
    final errors = _check(_pages[_page]);
    if (errors.isNotEmpty) {
      _showErrors(_page, errors);
    } else {
      setState(() {
        _page++;
        _errors = {};
      });
    }
  }

  void _snack(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _submit() async {
    final pages = _pages;
    for (var i = 0; i < pages.length; i++) {
      final errors = _check(pages[i]);
      if (errors.isNotEmpty) {
        _showErrors(i, errors);
        return;
      }
    }
    if (widget.preview) {
      _snack('Aperçu : aucune réponse n’est enregistrée.');
      return;
    }
    if (_response.ivName.trim().isEmpty) {
      setState(() => _page = 0);
      _snack('Indiquez le nom du commercial.');
      return;
    }
    // Les réponses devenues masquées ne sont pas conservées.
    final hidden = [
      for (final q in _structure!.allQuestions)
        if (!Scoring.isVisible(q, _structure!, _response.answers)) q.id,
    ];
    for (final id in hidden) {
      _response.setAnswer('', id, null);
    }
    _saveTimer?.cancel();
    _response
      ..status = AssessmentStatus.completed
      ..snapshot = _structure;
    _dirty = true;
    await _flush();
    if (mounted) setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    final structure = _structure;
    final scheme = Theme.of(context).colorScheme;
    if (structure == null || _pages.isEmpty) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Ce formulaire est vide ou supprimé.')),
      );
    }
    final pages = _pages;
    if (_page >= pages.length) _page = pages.length - 1;

    return Scaffold(
      backgroundColor: scheme.surfaceContainerLow,
      appBar: AppBar(
        title: Text(
          widget.preview ? 'Aperçu — ${structure.title}' : structure.title,
        ),
      ),
      body: _sent ? _thanks(context) : _content(context, pages),
    );
  }

  Widget _thanks(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.check_circle, size: 64, color: Colors.green),
        const SizedBox(height: 16),
        Text(
          'Merci, vos réponses sont enregistrées.',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          children: [
            if (widget.template != null)
              OutlinedButton(
                onPressed: () => setState(() {
                  _response = _newResponse();
                  _structure = widget.template!.structure;
                  _generation++;
                  _page = 0;
                  _errors = {};
                  _sent = false;
                }),
                child: const Text('Nouvelle réponse'),
              ),
            FilledButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: const Text('Terminer'),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _content(BuildContext context, List<FormSection> pages) {
    final section = pages[_page];
    final theme = Theme.of(context);
    var number = 0;
    for (var i = 0; i < _page; i++) {
      number += _visible(pages[i]).length;
    }
    final last = _page == pages.length - 1;

    return Column(
      children: [
        LinearProgressIndicator(value: (_page + 1) / pages.length),
        Expanded(
          child: SingleChildScrollView(
            key: ValueKey('page-$_generation-${section.id}'),
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_page == 0) _identity(),
                    Card(
                      color: theme.colorScheme.primary,
                      child: ListTile(
                        title: Text(
                          section.title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: theme.colorScheme.onPrimary,
                          ),
                        ),
                        subtitle: section.description.isEmpty
                            ? null
                            : Text(
                                section.description,
                                style: TextStyle(
                                  color: theme.colorScheme.onPrimary,
                                ),
                              ),
                      ),
                    ),
                    for (final q in _visible(section))
                      _questionCard(section, q, ++number),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (_page > 0)
                          OutlinedButton(
                            onPressed: () => setState(() {
                              _page--;
                              _errors = {};
                            }),
                            child: const Text('Précédent'),
                          ),
                        const SizedBox(width: 12),
                        FilledButton(
                          onPressed: last ? _submit : _next,
                          child: Text(last ? 'Envoyer' : 'Suivant'),
                        ),
                        const Spacer(),
                        Text('Page ${_page + 1} sur ${pages.length}'),
                      ],
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _identity() {
    final names = [
      ..._ivNames,
      if (_response.ivName.isNotEmpty && !_ivNames.contains(_response.ivName))
        _response.ivName,
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 320,
              child: _ivNames.isEmpty
                  ? TextFormField(
                      key: ValueKey('name-$_generation'),
                      initialValue: _response.ivName,
                      decoration: const InputDecoration(
                        labelText: 'Nom du commercial *',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (v) {
                        _response.ivName = v;
                        _changed();
                      },
                    )
                  : DropdownButtonFormField<String>(
                      key: ValueKey('iv-$_generation'),
                      initialValue: _response.ivName.isEmpty
                          ? null
                          : _response.ivName,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Commercial (IV) *',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final n in names)
                          DropdownMenuItem(value: n, child: Text(n)),
                      ],
                      onChanged: (v) {
                        _response.ivName = v ?? '';
                        _changed();
                      },
                    ),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(Scoring.formatDate(_response.assessmentDate)),
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _response.assessmentDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (picked != null && mounted) {
                  setState(() => _response.assessmentDate = picked);
                  _changed();
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _questionCard(FormSection section, Question q, int number) {
    final theme = Theme.of(context);
    final error = _errors[q.id];
    return Card(
      key: _keys.putIfAbsent(q.id, GlobalKey.new),
      shape: error == null
          ? null
          : RoundedRectangleBorder(
              side: BorderSide(color: theme.colorScheme.error),
              borderRadius: BorderRadius.circular(12),
            ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text.rich(
              TextSpan(
                text: '$number. ${q.text}',
                children: [
                  if (q.required)
                    TextSpan(
                      text: ' *',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                ],
              ),
              style: theme.textTheme.titleMedium,
            ),
            if (q.description != null) Text(q.description!),
            const SizedBox(height: 12),
            QuestionInput(
              key: ValueKey('$_generation-${_response.assessmentId}-${q.id}'),
              question: q,
              answer: _response.answers[q.id],
              onChanged: (a) {
                setState(() {
                  _response.setAnswer(section.id, q.id, a);
                  _errors.remove(q.id);
                });
                _changed();
              },
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  error,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
