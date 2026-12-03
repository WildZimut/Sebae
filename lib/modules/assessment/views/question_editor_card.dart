import 'package:flutter/material.dart';

import '../models/question.dart';
import '../models/question_type.dart';
import '../services/scoring_service.dart';
import '../widgets/question_input.dart';
import 'string_list_editor.dart';

/// Types proposés à la création (`checkbox` est un ancien alias).
final List<QuestionType> editableTypes = [
  for (final t in QuestionType.values)
    if (t != QuestionType.checkbox) t,
];

const _columnTypes = [
  QuestionType.text,
  QuestionType.number,
  QuestionType.scale,
  QuestionType.select,
  QuestionType.multiselect,
  QuestionType.boolean,
  QuestionType.date,
];

/// Réglages d'une question, affichés dans sa carte dépliée.
class QuestionEditorForm extends StatelessWidget {
  final Question question;

  /// Questions précédentes pouvant conditionner l'affichage.
  final List<Question> conditionSources;
  final ValueChanged<Question> onChanged;

  const QuestionEditorForm({
    super.key,
    required this.question,
    required this.conditionSources,
    required this.onChanged,
  });

  Question get q => question;

  void _set(Map<String, dynamic> changes) => onChanged(q.update(changes));

  static String? _text(String v) => v.trim().isEmpty ? null : v;
  static num? _num(String v) => num.tryParse(v.trim().replaceAll(',', '.'));

  Widget _field(
    String label,
    Object? value,
    ValueChanged<String> onText, {
    double? width,
    String? name,
  }) {
    final field = TextFormField(
      key: ValueKey('${q.id}-${name ?? label}'),
      initialValue: value == null
          ? ''
          : value is num
          ? Scoring.formatNumber(value)
          : '$value',
      decoration: InputDecoration(labelText: label),
      onChanged: onText,
    );
    return width == null ? field : SizedBox(width: width, child: field);
  }

  Widget _switch(String label, bool value, ValueChanged<bool> onSwitch) =>
      FilterChip(label: Text(label), selected: value, onSelected: onSwitch);

  /// Conserve les bonnes réponses quand une option est renommée.
  void _setOptions(List<String> next) {
    final old = q.options ?? const <String>[];
    var correct = q.correctAnswers;
    final reordered =
        old.length == next.length &&
        old.toSet().containsAll(next) &&
        next.toSet().containsAll(old);
    if (correct != null && !reordered) {
      correct = old.length == next.length
          ? [
              for (var i = 0; i < old.length; i++)
                if (correct.contains(old[i])) next[i],
            ]
          : [
              for (final c in correct)
                if (next.contains(c)) c,
            ];
    }
    _set({'options': next, 'correctAnswers': correct});
  }

  void _setCorrect(String value, bool on) {
    final current = {...?q.correctAnswers};
    if (q.type == QuestionType.select || q.type == QuestionType.boolean) {
      current.clear();
    }
    if (on) {
      current.add(value);
    } else {
      current.remove(value);
    }
    _set({'correctAnswers': current.isEmpty ? null : current.toList()});
  }

  @override
  Widget build(BuildContext context) {
    final isChoice = q.type.isMultiChoice || q.type == QuestionType.select;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 16,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            _field(
              'Question',
              q.text,
              (v) => _set({'text': v}),
              width: 520,
            ),
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<QuestionType>(
                key: ValueKey('${q.id}-type-${q.type}'),
                initialValue: q.type == QuestionType.checkbox
                    ? QuestionType.multiselect
                    : q.type,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Type'),
                items: [
                  for (final t in editableTypes)
                    DropdownMenuItem(value: t, child: Text(t.label)),
                ],
                onChanged: (t) {
                  if (t == null) return;
                  final blank = Question.blank(t).toJson();
                  _set({
                    'type': t.toJson(),
                    'correctAnswers': null,
                    // Ajoute les réglages manquants du nouveau type.
                    for (final key in [
                      'options',
                      'statements',
                      'columns',
                      'min',
                      'max',
                    ])
                      if (q.toJson()[key] == null && blank[key] != null)
                        key: blank[key],
                  });
                },
              ),
            ),
          ],
        ),
        _field(
          'Description (facultative)',
          q.description,
          (v) => _set({'description': _text(v)}),
        ),
        const SizedBox(height: 12),
        ..._typeSettings(isChoice),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _switch('Obligatoire', q.required, (v) => _set({'required': v})),
            if (q.type == QuestionType.text)
              _switch(
                'Réponse longue',
                q.longText,
                (v) => _set({'longText': v}),
              ),
            if (isChoice)
              _switch(
                'Option « Autre »',
                q.allowOther,
                (v) => _set({'allowOther': v}),
              ),
            if (q.type == QuestionType.select && !q.allowOther)
              _switch(
                'Liste déroulante',
                q.dropdown,
                (v) => _set({'dropdown': v}),
              ),
          ],
        ),
        _scoring(isChoice),
        _condition(),
      ],
    );
  }

  List<Widget> _typeSettings(bool isChoice) {
    if (isChoice || q.type == QuestionType.ranking) {
      return [
        StringListEditor(
          key: ValueKey('${q.id}-options'),
          values: q.options ?? const [],
          itemLabel: 'Option',
          addLabel: 'Ajouter une option',
          onChanged: _setOptions,
          checked: isChoice && q.points > 0 ? {...?q.correctAnswers} : null,
          onChecked: _setCorrect,
        ),
        if (q.type.isMultiChoice)
          Wrap(
            spacing: 16,
            children: [
              _field(
                'Sélections min',
                q.minSelections,
                (v) => _set({'minSelections': int.tryParse(v)}),
                width: 160,
              ),
              _field(
                'Sélections max',
                q.maxSelections,
                (v) => _set({'maxSelections': int.tryParse(v)}),
                width: 160,
              ),
            ],
          ),
      ];
    }
    switch (q.type) {
      case QuestionType.likert:
        return [
          const Text('Énoncés (lignes)'),
          StringListEditor(
            key: ValueKey('${q.id}-statements'),
            values: q.statements ?? const [],
            itemLabel: 'Énoncé',
            addLabel: 'Ajouter un énoncé',
            onChanged: (v) => _set({'statements': v}),
          ),
          const Text('Choix (colonnes)'),
          StringListEditor(
            key: ValueKey('${q.id}-likert-options'),
            values: q.options ?? const [],
            itemLabel: 'Choix',
            addLabel: 'Ajouter un choix',
            onChanged: _setOptions,
          ),
        ];
      case QuestionType.table:
        return [_TableSettings(question: q, onChanged: onChanged)];
      case QuestionType.text:
        return [
          Wrap(
            spacing: 16,
            children: [
              _field(
                'Texte d’aide',
                q.placeholder,
                (v) => _set({'placeholder': _text(v)}),
                width: 360,
              ),
              _field(
                'Longueur max',
                q.maxLength,
                (v) => _set({'maxLength': int.tryParse(v)}),
                width: 160,
              ),
            ],
          ),
        ];
      case QuestionType.number:
      case QuestionType.scale:
      case QuestionType.rating:
        return [
          Wrap(
            spacing: 16,
            children: [
              if (q.type != QuestionType.rating)
                _field(
                  'Valeur min',
                  q.min,
                  (v) => _set({'min': _num(v)}),
                  width: 140,
                ),
              _field(
                'Valeur max',
                q.max,
                (v) => _set({'max': _num(v)}),
                width: 140,
              ),
              if (q.type == QuestionType.scale)
                for (final end in ['min', 'max']) _endLabel(end),
            ],
          ),
        ];
      case QuestionType.boolean:
        return [
          Wrap(
            spacing: 16,
            children: [
              _field(
                'Libellé « Oui »',
                q.trueLabel,
                (v) => _set({'trueLabel': _text(v)}),
                width: 200,
              ),
              _field(
                'Libellé « Non »',
                q.falseLabel,
                (v) => _set({'falseLabel': _text(v)}),
                width: 200,
              ),
            ],
          ),
        ];
      default:
        return const [];
    }
  }

  Widget _endLabel(String end) {
    final bound = (end == 'min' ? q.min ?? 1 : q.max ?? 5).toInt();
    return _field(
      'Libellé du $end ($bound)',
      q.labels?[bound],
      (v) {
        final labels = {...?q.labels};
        if (v.trim().isEmpty) {
          labels.remove(bound);
        } else {
          labels[bound] = v;
        }
        _set({
          'labels': labels.isEmpty
              ? null
              : labels.map((k, value) => MapEntry('$k', value)),
        });
      },
      width: 200,
      name: 'label-$end-$bound',
    );
  }

  Widget _scoring(bool isChoice) {
    final auto =
        isChoice ||
        q.type == QuestionType.boolean ||
        q.type == QuestionType.text ||
        q.type == QuestionType.number;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _field(
          'Points (0 = non notée)',
          q.points == 0 ? null : q.points,
          (v) => _set({'points': _num(v) ?? 0}),
          width: 200,
        ),
        if (q.points > 0 && q.type == QuestionType.boolean)
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('Bonne réponse :'),
              for (final v in const [true, false])
                ChoiceChip(
                  label: Text(Scoring.boolLabel(q, v)),
                  selected: q.correctAnswers?.contains('$v') ?? false,
                  onSelected: (on) => _setCorrect('$v', on),
                ),
            ],
          ),
        if (q.points > 0 &&
            (q.type == QuestionType.text || q.type == QuestionType.number))
          _field(
            'Réponses acceptées (séparées par ;) — vide = note manuelle',
            q.correctAnswers?.join(';'),
            (v) {
              final values = [
                for (final part in v.split(';'))
                  if (part.trim().isNotEmpty) part.trim(),
              ];
              _set({'correctAnswers': values.isEmpty ? null : values});
            },
            name: 'accepted',
          ),
        if (q.points > 0 && isChoice)
          const Text('Cochez les bonnes réponses devant les options.'),
        if (q.points > 0 && !auto)
          const Text('Ce type de question se note à la main.'),
      ],
    );
  }

  Widget _condition() {
    final sources = [
      for (final s in conditionSources)
        if (s.type == QuestionType.boolean ||
            s.type == QuestionType.select ||
            s.type.isMultiChoice)
          s,
    ];
    if (sources.isEmpty && q.showIfQuestionId == null) {
      return const SizedBox.shrink();
    }
    Question? source;
    for (final s in sources) {
      if (s.id == q.showIfQuestionId) source = s;
    }
    final values = source == null
        ? const <String>[]
        : source.type == QuestionType.boolean
        ? const ['true', 'false']
        : cleanOptions(source.options);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          key: ValueKey('${q.id}-condition-${q.showIfQuestionId}'),
          initialValue: source?.id ?? '',
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Afficher seulement si la question…',
          ),
          items: [
            const DropdownMenuItem(value: '', child: Text('Toujours afficher')),
            for (final s in sources)
              DropdownMenuItem(
                value: s.id,
                child: Text(s.text, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (id) => _set({
            'showIfQuestionId': id == null || id.isEmpty ? null : id,
            'showIfValues': null,
          }),
        ),
        if (source != null) ...[
          const Text('…a pour réponse :'),
          Wrap(
            spacing: 8,
            children: [
              for (final v in values)
                FilterChip(
                  label: Text(
                    source.type == QuestionType.boolean
                        ? Scoring.boolLabel(source, v == 'true')
                        : v,
                  ),
                  selected: q.showIfValues?.contains(v) ?? false,
                  onSelected: (on) {
                    final next = {...?q.showIfValues};
                    on ? next.add(v) : next.remove(v);
                    _set({'showIfValues': next.toList()});
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _TableSettings extends StatefulWidget {
  final Question question;
  final ValueChanged<Question> onChanged;

  const _TableSettings({required this.question, required this.onChanged});

  @override
  State<_TableSettings> createState() => _TableSettingsState();
}

class _TableSettingsState extends State<_TableSettings> {
  late final List<int> _ids = [
    for (var i = 0; i < (q.columns?.length ?? 0); i++) i,
  ];
  late int _nextId = _ids.length;

  Question get q => widget.question;
  List<TableColumn> get _columns => q.columns ?? const [];

  /// Libellés préremplis de la première colonne.
  List<String> get _rowLabels => [
    for (final row in q.rows ?? const <Map<String, dynamic>>[])
      if (row.isNotEmpty) '${row.values.first}',
  ];

  void _save(List<TableColumn> columns, List<String> labels) {
    final first = columns.isEmpty ? null : columns.first.name;
    widget.onChanged(
      q.update({
        'columns': [for (final c in columns) c.toJson()],
        'rows': first == null || labels.isEmpty
            ? null
            : [
                for (final label in labels) {first: label},
              ],
      }),
    );
  }

  void _setColumn(int i, Map<String, dynamic> changes) {
    final json = _columns[i].toJson()..addAll(changes);
    json.removeWhere((_, v) => v == null);
    _save([..._columns]..[i] = TableColumn.fromJson(json), _rowLabels);
  }

  @override
  Widget build(BuildContext context) {
    final names = [for (final c in _columns) c.name.trim()];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Colonnes'),
        for (var i = 0; i < _columns.length; i++)
          Card.outlined(
            key: ValueKey(_ids[i]),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    children: [
                      SizedBox(
                        width: 260,
                        child: TextFormField(
                          initialValue: _columns[i].name,
                          decoration: const InputDecoration(
                            labelText: 'Nom de la colonne',
                          ),
                          onChanged: (v) => _setColumn(i, {'name': v}),
                        ),
                      ),
                      SizedBox(
                        width: 200,
                        child: DropdownButtonFormField<QuestionType>(
                          initialValue: _columns[i].type == QuestionType.rating
                              ? QuestionType.scale
                              : _columns[i].type == QuestionType.checkbox
                              ? QuestionType.multiselect
                              : _columnTypes.contains(_columns[i].type)
                              ? _columns[i].type
                              : QuestionType.text,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Type'),
                          items: [
                            for (final t in _columnTypes)
                              DropdownMenuItem(
                                value: t,
                                child: Text(
                                  t == QuestionType.scale
                                      ? 'Note (liste)'
                                      : t.label,
                                ),
                              ),
                          ],
                          onChanged: (t) {
                            if (t != null) _setColumn(i, {'type': t.toJson()});
                          },
                        ),
                      ),
                      FilterChip(
                        label: const Text('Obligatoire'),
                        selected: _columns[i].required,
                        onSelected: (v) => _setColumn(i, {'required': v}),
                      ),
                      IconButton(
                        tooltip: 'Monter la colonne',
                        icon: const Icon(Icons.arrow_upward, size: 18),
                        onPressed: i == 0
                            ? null
                            : () {
                                final labels = _rowLabels;
                                final next = [..._columns];
                                next.insert(i - 1, next.removeAt(i));
                                _ids.insert(i - 1, _ids.removeAt(i));
                                _save(next, labels);
                              },
                      ),
                      IconButton(
                        tooltip: 'Supprimer la colonne',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () {
                          final labels = _rowLabels;
                          _ids.removeAt(i);
                          _save([..._columns]..removeAt(i), labels);
                        },
                      ),
                    ],
                  ),
                  if (_columns[i].type == QuestionType.scale ||
                      _columns[i].type == QuestionType.rating)
                    Wrap(
                      spacing: 12,
                      children: [
                        for (final bound in ['min', 'max'])
                          SizedBox(
                            width: 100,
                            child: TextFormField(
                              initialValue:
                                  '${bound == 'min' ? _columns[i].scaleMin : _columns[i].scaleMax}',
                              decoration: InputDecoration(labelText: bound),
                              onChanged: (v) =>
                                  _setColumn(i, {bound: int.tryParse(v)}),
                            ),
                          ),
                      ],
                    ),
                  if (_columns[i].type == QuestionType.select ||
                      _columns[i].type.isMultiChoice)
                    StringListEditor(
                      key: ValueKey('options-${_ids[i]}'),
                      values: _columns[i].options ?? const [],
                      itemLabel: 'Choix',
                      addLabel: 'Ajouter un choix',
                      onChanged: (v) => _setColumn(i, {'options': v}),
                    ),
                ],
              ),
            ),
          ),
        if (names.toSet().length != names.length || names.contains(''))
          Text(
            'Chaque colonne doit avoir un nom unique.',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.view_column),
            label: const Text('Ajouter une colonne'),
            onPressed: () {
              _ids.add(_nextId++);
              _save([
                ..._columns,
                TableColumn(
                  name: 'Colonne ${_columns.length + 1}',
                  type: QuestionType.text,
                ),
              ], _rowLabels);
            },
          ),
        ),
        const Text('Lignes préremplies (première colonne)'),
        StringListEditor(
          key: ValueKey('${q.id}-rows'),
          values: _rowLabels,
          itemLabel: 'Ligne',
          addLabel: 'Ajouter une ligne préremplie',
          onChanged: (labels) => _save(_columns, labels),
        ),
        FilterChip(
          label: const Text('Le répondant peut ajouter des lignes'),
          selected: q.allowAddRows,
          onSelected: (v) => widget.onChanged(q.update({'allowAddRows': v})),
        ),
      ],
    );
  }
}
