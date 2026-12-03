import 'package:flutter/material.dart';

/// Édition d'une liste de libellés (options, lignes) façon Forms : Entrée
/// ajoute une ligne, les flèches réordonnent.
class StringListEditor extends StatefulWidget {
  final List<String> values;
  final String itemLabel;
  final String addLabel;
  final ValueChanged<List<String>> onChanged;

  /// Case « bonne réponse » affichée devant chaque ligne.
  final Set<String>? checked;
  final void Function(String value, bool checked)? onChecked;

  const StringListEditor({
    super.key,
    required this.values,
    required this.itemLabel,
    required this.addLabel,
    required this.onChanged,
    this.checked,
    this.onChecked,
  });

  @override
  State<StringListEditor> createState() => _StringListEditorState();
}

class _StringListEditorState extends State<StringListEditor> {
  late final List<(int, String)> _items = [
    for (var i = 0; i < widget.values.length; i++) (i, widget.values[i]),
  ];
  late int _nextId = widget.values.length;
  int? _focusId;

  void _emit() => widget.onChanged([for (final item in _items) item.$2]);

  void _add() {
    setState(() {
      _focusId = _nextId;
      _items.add((_nextId++, '${widget.itemLabel} ${_items.length + 1}'));
    });
    _emit();
  }

  void _move(int from, int to) {
    setState(() => _items.insert(to, _items.removeAt(from)));
    _emit();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < _items.length; i++)
        Padding(
          key: ValueKey(_items[i].$1),
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              if (widget.checked != null)
                Tooltip(
                  message: 'Bonne réponse',
                  child: Checkbox(
                    value: widget.checked!.contains(_items[i].$2),
                    onChanged: (v) =>
                        widget.onChecked!(_items[i].$2, v ?? false),
                  ),
                ),
              Expanded(
                child: TextFormField(
                  initialValue: _items[i].$2,
                  autofocus: _items[i].$1 == _focusId,
                  decoration: const InputDecoration(isDense: true),
                  onChanged: (v) {
                    setState(() => _items[i] = (_items[i].$1, v));
                    _emit();
                  },
                  onFieldSubmitted: (_) => _add(),
                ),
              ),
              IconButton(
                tooltip: 'Monter',
                icon: const Icon(Icons.arrow_upward, size: 18),
                onPressed: i == 0 ? null : () => _move(i, i - 1),
              ),
              IconButton(
                tooltip: 'Descendre',
                icon: const Icon(Icons.arrow_downward, size: 18),
                onPressed: i == _items.length - 1
                    ? null
                    : () => _move(i, i + 1),
              ),
              IconButton(
                tooltip: 'Supprimer',
                icon: const Icon(Icons.close, size: 18),
                onPressed: () {
                  setState(() => _items.removeAt(i));
                  _emit();
                },
              ),
            ],
          ),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          icon: const Icon(Icons.add),
          label: Text(widget.addLabel),
          onPressed: _add,
        ),
      ),
    ],
  );
}
