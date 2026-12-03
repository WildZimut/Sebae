import 'package:flutter/material.dart';

import '../models/answer.dart';
import '../models/question.dart';
import '../models/question_type.dart';
import '../services/scoring_service.dart';

/// Liste sans vides ni doublons (les widgets de choix l'exigent).
List<String> cleanOptions(List<String>? options) => {
  for (final o in options ?? const <String>[])
    if (o.trim().isNotEmpty) o,
}.toList();

/// Saisie de la réponse à une question. [onChanged] reçoit `null` quand la
/// réponse est effacée.
class QuestionInput extends StatelessWidget {
  final Question question;
  final Answer? answer;
  final ValueChanged<Answer?> onChanged;

  const QuestionInput({
    super.key,
    required this.question,
    required this.answer,
    required this.onChanged,
  });

  Question get q => question;

  @override
  Widget build(BuildContext context) => switch (q.type) {
    QuestionType.text => _text(),
    QuestionType.number => _NumberField(
      initial: answer?.value,
      min: q.min,
      max: q.max,
      onChanged: (v) => onChanged(v == null ? null : NumberAnswer(v)),
    ),
    QuestionType.boolean => _boolean(),
    QuestionType.select => q.dropdown && !q.allowOther ? _dropdown() : _radios(),
    QuestionType.multiselect || QuestionType.checkbox => _checkboxes(),
    QuestionType.scale => _scale(),
    QuestionType.rating => _stars(),
    QuestionType.ranking => _ranking(context),
    QuestionType.date => _DateField(
      value: answer?.value is String ? answer!.value as String : '',
      onChanged: (v) => onChanged(v == null ? null : TextAnswer(v)),
    ),
    QuestionType.likert => _LikertGrid(
      question: q,
      value: answer is LikertAnswer
          ? (answer as LikertAnswer).value
          : const {},
      onChanged: (v) => onChanged(v.isEmpty ? null : LikertAnswer(v)),
    ),
    QuestionType.table => _TableInput(
      question: q,
      initial: answer is TableAnswer ? (answer as TableAnswer).value : null,
      onChanged: (rows) => onChanged(TableAnswer(rows)),
    ),
  };

  Widget _text() => TextFormField(
    initialValue: answer?.value is String ? answer!.value as String : '',
    maxLength: q.maxLength != null && q.maxLength! > 0 ? q.maxLength : null,
    minLines: q.longText ? 3 : 1,
    maxLines: q.longText ? 8 : 1,
    decoration: InputDecoration(
      hintText: q.placeholder ?? 'Entrez votre réponse',
      border: const OutlineInputBorder(),
    ),
    onChanged: (v) => onChanged(v.trim().isEmpty ? null : TextAnswer(v)),
  );

  Widget _boolean() => RadioGroup<bool>(
    groupValue: answer?.value is bool ? answer!.value as bool : null,
    onChanged: (v) => onChanged(v == null ? null : BooleanAnswer(v)),
    child: Column(
      children: [
        for (final v in const [true, false])
          RadioListTile<bool>(
            value: v,
            toggleable: true,
            title: Text(Scoring.boolLabel(q, v)),
          ),
      ],
    ),
  );

  Widget _dropdown() {
    final options = cleanOptions(q.options);
    final value = answer?.value;
    return DropdownButtonFormField<String>(
      initialValue: value is String && options.contains(value) ? value : null,
      isExpanded: true,
      decoration: const InputDecoration(
        hintText: 'Sélectionnez votre réponse',
        border: OutlineInputBorder(),
      ),
      items: [
        for (final o in options) DropdownMenuItem(value: o, child: Text(o)),
      ],
      onChanged: (v) => onChanged(v == null ? null : SelectAnswer(v)),
    );
  }

  static const _other = '\u0000autre';

  Widget _radios() {
    final options = cleanOptions(q.options);
    final value = answer?.value is String ? answer!.value as String : null;
    final isOther = value != null && !options.contains(value);
    return RadioGroup<String>(
      groupValue: isOther ? _other : value,
      onChanged: (v) {
        if (v == null) {
          onChanged(null);
        } else {
          onChanged(SelectAnswer(v == _other ? '' : v));
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final o in options)
            RadioListTile<String>(value: o, toggleable: true, title: Text(o)),
          if (q.allowOther) ...[
            const RadioListTile<String>(
              value: _other,
              toggleable: true,
              title: Text('Autre'),
            ),
            if (isOther) _otherField(value, (t) => onChanged(SelectAnswer(t))),
          ],
        ],
      ),
    );
  }

  Widget _otherField(String initial, ValueChanged<String> onText) => Padding(
    padding: const EdgeInsets.only(left: 56, bottom: 8),
    child: TextFormField(
      key: ValueKey('${q.id}-autre'),
      initialValue: initial,
      autofocus: initial.isEmpty,
      decoration: const InputDecoration(hintText: 'Précisez', isDense: true),
      onChanged: onText,
    ),
  );

  Widget _checkboxes() {
    final options = cleanOptions(q.options);
    final raw = answer?.value;
    final values = raw is List ? [for (final e in raw) '$e'] : <String>[];
    final known = [
      for (final v in values)
        if (options.contains(v)) v,
    ];
    final others = [
      for (final v in values)
        if (!options.contains(v)) v,
    ];

    void emit(List<String> next) {
      if (next.isEmpty) {
        onChanged(null);
      } else {
        onChanged(
          q.type == QuestionType.checkbox
              ? CheckboxAnswer(next)
              : MultiSelectAnswer(next),
        );
      }
    }

    final max = q.maxSelections ?? 0;
    final full = max > 0 && values.length >= max;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (max > 0) Text('Choisissez au plus $max réponses.'),
        for (final o in options)
          CheckboxListTile(
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(o),
            value: known.contains(o),
            onChanged: full && !known.contains(o)
                ? null
                : (checked) => emit([
                    for (final x in options)
                      if (x == o ? checked == true : known.contains(x)) x,
                    ...others,
                  ]),
          ),
        if (q.allowOther) ...[
          CheckboxListTile(
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('Autre'),
            value: others.isNotEmpty,
            onChanged: full && others.isEmpty
                ? null
                : (checked) => emit([...known, if (checked == true) '']),
          ),
          if (others.isNotEmpty)
            _otherField(others.first, (t) => emit([...known, t])),
        ],
      ],
    );
  }

  Widget _scale() {
    final min = (q.min ?? 1).toInt();
    final rawMax = (q.max ?? 5).toInt();
    final max = rawMax > min ? rawMax : min + 1;
    final value = answer?.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = min; i <= max; i++)
              ChoiceChip(
                label: Text('$i'),
                showCheckmark: false,
                selected: value == i,
                onSelected: (on) => onChanged(on ? ScaleAnswer(i) : null),
              ),
          ],
        ),
        if (q.labels != null && q.labels!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              (q.labels!.entries.toList()
                    ..sort((a, b) => a.key.compareTo(b.key)))
                  .map((e) => '${e.key} = ${e.value}')
                  .join('   ·   '),
              style: const TextStyle(fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _stars() {
    final max = (q.max ?? 5).toInt().clamp(2, 10);
    final value = answer?.value is int ? answer!.value as int : 0;
    return Wrap(
      children: [
        for (var i = 1; i <= max; i++)
          IconButton(
            tooltip: '$i / $max',
            onPressed: () => onChanged(i == value ? null : ScaleAnswer(i)),
            icon: Icon(
              i <= value ? Icons.star : Icons.star_border,
              color: Colors.amber.shade700,
              size: 30,
            ),
          ),
      ],
    );
  }

  Widget _ranking(BuildContext context) {
    final options = cleanOptions(q.options);
    final saved = answer is RankingAnswer
        ? (answer as RankingAnswer).sortedOptions
        : <String>[];
    final ordered = [
      for (final o in saved)
        if (options.contains(o)) o,
      for (final o in options)
        if (!saved.contains(o)) o,
    ];

    void emit(List<String> next) => onChanged(
      RankingAnswer({for (var i = 0; i < next.length; i++) next[i]: i + 1}),
    );

    void move(int from, int to) {
      final next = [...ordered];
      next.insert(to, next.removeAt(from));
      emit(next);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Glissez ou utilisez les flèches (1 = en tête).'),
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: ordered.length,
          onReorderItem: move,
          itemBuilder: (context, i) => Card(
            key: ValueKey(ordered[i]),
            child: ListTile(
              leading: ReorderableDragStartListener(
                index: i,
                child: const Icon(Icons.drag_indicator),
              ),
              title: Text('${i + 1}. ${ordered[i]}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Monter',
                    icon: const Icon(Icons.arrow_upward),
                    onPressed: i == 0 ? null : () => move(i, i - 1),
                  ),
                  IconButton(
                    tooltip: 'Descendre',
                    icon: const Icon(Icons.arrow_downward),
                    onPressed: i == ordered.length - 1
                        ? null
                        : () => move(i, i + 1),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (answer == null)
          TextButton.icon(
            icon: const Icon(Icons.check),
            label: const Text('Valider cet ordre'),
            onPressed: () => emit(ordered),
          ),
      ],
    );
  }
}

class _NumberField extends StatelessWidget {
  final Object? initial;
  final num? min;
  final num? max;
  final ValueChanged<num?> onChanged;

  const _NumberField({
    super.key,
    required this.initial,
    this.min,
    this.max,
    required this.onChanged,
  });

  static num? _parse(String s) => num.tryParse(s.trim().replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) {
    final value = initial;
    return TextFormField(
      initialValue: value is num ? Scoring.formatNumber(value) : '',
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (s) => s == null || s.trim().isEmpty || _parse(s) != null
          ? null
          : 'Saisissez un nombre.',
      decoration: InputDecoration(
        hintText: min != null && max != null
            ? 'Nombre entre ${Scoring.formatNumber(min!)} et '
                  '${Scoring.formatNumber(max!)}'
            : 'Saisissez un nombre',
        border: const OutlineInputBorder(),
      ),
      onChanged: (s) => onChanged(_parse(s)),
    );
  }
}

class _DateField extends StatelessWidget {
  final String value;
  final ValueChanged<String?> onChanged;

  const _DateField({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final date = DateTime.tryParse(value);
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: date ?? DateTime.now(),
          firstDate: DateTime(1900),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          onChanged(picked.toIso8601String().substring(0, 10));
        }
      },
      child: InputDecorator(
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          suffixIcon: date == null
              ? const Icon(Icons.calendar_today)
              : IconButton(
                  tooltip: 'Effacer',
                  icon: const Icon(Icons.clear),
                  onPressed: () => onChanged(null),
                ),
        ),
        child: Text(
          date == null ? 'Choisir une date' : Scoring.formatDate(date),
        ),
      ),
    );
  }
}

/// Grille façon Forms : un énoncé par ligne, un seul choix par ligne.
class _LikertGrid extends StatelessWidget {
  final Question question;
  final Map<String, String> value;
  final ValueChanged<Map<String, String>> onChanged;

  const _LikertGrid({
    required this.question,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final statements = cleanOptions(question.statements);
    final options = cleanOptions(question.options);
    if (statements.isEmpty || options.isEmpty) {
      return const Text('Grille à compléter dans l’éditeur.');
    }
    final stripe = Theme.of(context).colorScheme.surfaceContainerHighest;

    void pick(String statement, String option) {
      final next = {...value};
      if (next[statement] == option) {
        next.remove(statement);
      } else {
        next[statement] = option;
      }
      onChanged(next);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // Défilement horizontal quand la fenêtre est trop étroite.
        final needed = 220.0 + options.length * 110.0;
        final width = constraints.maxWidth > needed
            ? constraints.maxWidth
            : needed;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Table(
              columnWidths: const {0: FlexColumnWidth(2)},
              defaultColumnWidth: const FlexColumnWidth(),
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  children: [
                    const SizedBox.shrink(),
                    for (final o in options)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(o, textAlign: TextAlign.center),
                      ),
                  ],
                ),
                for (var i = 0; i < statements.length; i++)
                  TableRow(
                    decoration: BoxDecoration(color: i.isEven ? stripe : null),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(statements[i]),
                      ),
                      for (final o in options)
                        IconButton(
                          tooltip: '${statements[i]} : $o',
                          isSelected: value[statements[i]] == o,
                          icon: const Icon(Icons.radio_button_unchecked),
                          selectedIcon: const Icon(Icons.radio_button_checked),
                          onPressed: () => pick(statements[i], o),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Tableau de saisie à colonnes typées, avec lignes préremplies et ajoutables.
class _TableInput extends StatefulWidget {
  final Question question;
  final List<Map<String, dynamic>>? initial;
  final ValueChanged<List<Map<String, dynamic>>> onChanged;

  const _TableInput({
    required this.question,
    required this.initial,
    required this.onChanged,
  });

  @override
  State<_TableInput> createState() => _TableInputState();
}

class _TableInputState extends State<_TableInput> {
  final List<Map<String, dynamic>> _rows = [];

  /// Identifiant stable par ligne, pour que les champs suivent les bonnes
  /// valeurs après une suppression.
  final List<int> _ids = [];
  int _nextId = 0;

  Question get q => widget.question;
  List<Map<String, dynamic>> get _fixed => Scoring.fixedRows(q);

  @override
  void initState() {
    super.initState();
    final saved = widget.initial ?? const <Map<String, dynamic>>[];
    final count = saved.length > _fixed.length ? saved.length : _fixed.length;
    for (var i = 0; i < count; i++) {
      _add({
        if (i < saved.length) ...saved[i],
        if (i < _fixed.length) ..._fixed[i],
      });
    }
    if (_rows.isEmpty) _add({});
  }

  void _add(Map<String, dynamic> row) {
    _rows.add(row);
    _ids.add(_nextId++);
  }

  void _emit() => widget.onChanged([
    for (final row in _rows) Map<String, dynamic>.from(row),
  ]);

  void _set(int row, String column, Object? value) {
    setState(() {
      if (value == null || value == '') {
        _rows[row].remove(column);
      } else {
        _rows[row][column] = value;
      }
    });
    _emit();
  }

  static double _width(TableColumn c) => switch (c.type) {
    QuestionType.number => 120,
    QuestionType.boolean => 130,
    QuestionType.scale || QuestionType.rating => 130,
    QuestionType.date => 170,
    QuestionType.select => 190,
    QuestionType.multiselect || QuestionType.checkbox => 260,
    _ => 220,
  };

  Widget _cell(int i, TableColumn c) {
    final value = _rows[i][c.name];
    if (i < _fixed.length && _fixed[i].containsKey(c.name)) {
      return Text(
        '${_fixed[i][c.name]}',
        style: const TextStyle(fontWeight: FontWeight.w600),
      );
    }
    const decoration = InputDecoration(
      isDense: true,
      border: OutlineInputBorder(),
    );
    final key = ValueKey('${q.id}-${_ids[i]}-${c.name}');

    DropdownButtonFormField<Object> dropdown(Map<Object, String> items) =>
        DropdownButtonFormField<Object>(
          key: ValueKey('$key-$value'),
          initialValue: items.containsKey(value) ? value as Object : null,
          isExpanded: true,
          decoration: decoration,
          items: [
            const DropdownMenuItem<Object>(value: '', child: Text('—')),
            for (final e in items.entries)
              DropdownMenuItem<Object>(value: e.key, child: Text(e.value)),
          ],
          onChanged: (v) => _set(i, c.name, v),
        );

    switch (c.type) {
      case QuestionType.number:
        return _NumberField(
          key: key,
          initial: value,
          min: c.min,
          max: c.max,
          onChanged: (v) => _set(i, c.name, v),
        );
      case QuestionType.scale:
      case QuestionType.rating:
        return dropdown({
          for (var n = c.scaleMin; n <= c.scaleMax; n++) n: '$n',
        });
      case QuestionType.boolean:
        return dropdown({true: 'Oui', false: 'Non'});
      case QuestionType.select:
        return dropdown({for (final o in cleanOptions(c.options)) o: o});
      case QuestionType.multiselect:
      case QuestionType.checkbox:
        final selected = value is List ? [for (final e in value) '$e'] : [];
        return Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final o in cleanOptions(c.options))
              FilterChip(
                label: Text(o),
                selected: selected.contains(o),
                onSelected: (on) {
                  final next = [
                    for (final x in cleanOptions(c.options))
                      if (x == o ? on : selected.contains(x)) x,
                  ];
                  _set(i, c.name, next.isEmpty ? null : next);
                },
              ),
          ],
        );
      case QuestionType.date:
        return _DateField(
          key: key,
          value: value is String ? value : '',
          onChanged: (v) => _set(i, c.name, v),
        );
      default:
        return TextFormField(
          key: key,
          initialValue: value?.toString() ?? '',
          minLines: 1,
          maxLines: 4,
          decoration: decoration,
          onChanged: (v) => _set(i, c.name, v),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final columns = <String, TableColumn>{
      for (final c in q.columns ?? const <TableColumn>[])
        if (c.name.trim().isNotEmpty) c.name: c,
    }.values.toList();
    if (columns.isEmpty) {
      return const Text('Tableau à compléter dans l’éditeur.');
    }
    final scheme = Theme.of(context).colorScheme;
    final removable = q.allowRemoveRows && _rows.length > _fixed.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final base = columns.fold<double>(0, (s, c) => s + _width(c));
            final actions = removable ? 48.0 : 0.0;
            // Les colonnes s'étirent pour remplir la largeur disponible.
            final available = constraints.maxWidth - actions - 2;
            final factor = available > base ? available / base : 1.0;
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Table(
                border: TableBorder.all(color: scheme.outlineVariant),
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                columnWidths: {
                  for (var j = 0; j < columns.length; j++)
                    j: FixedColumnWidth(_width(columns[j]) * factor),
                  if (removable) columns.length: const FixedColumnWidth(48),
                },
                children: [
                  TableRow(
                    decoration: BoxDecoration(color: scheme.primaryContainer),
                    children: [
                      for (final c in columns)
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Text(
                            c.required ? '${c.name} *' : c.name,
                            style: TextStyle(
                              color: scheme.onPrimaryContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      if (removable) const SizedBox.shrink(),
                    ],
                  ),
                  for (var i = 0; i < _rows.length; i++)
                    TableRow(
                      key: ValueKey(_ids[i]),
                      children: [
                        for (final c in columns)
                          Padding(
                            padding: const EdgeInsets.all(6),
                            child: _cell(i, c),
                          ),
                        if (removable)
                          i < _fixed.length
                              ? const SizedBox.shrink()
                              : IconButton(
                                  tooltip: 'Supprimer la ligne',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () {
                                    setState(() {
                                      _rows.removeAt(i);
                                      _ids.removeAt(i);
                                    });
                                    _emit();
                                  },
                                ),
                      ],
                    ),
                ],
              ),
            );
          },
        ),
        if (q.allowAddRows)
          TextButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Ajouter une ligne'),
            onPressed: () {
              setState(() => _add({}));
              _emit();
            },
          ),
      ],
    );
  }
}
