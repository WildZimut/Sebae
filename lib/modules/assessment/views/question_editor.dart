import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/question.dart';
import '../models/question_type.dart';
import '../services/assessment_structure_service.dart';

/// Dialogue d'édition d'une question
class QuestionEditorDialog extends StatefulWidget {
  final Question? question;
  final String? themeId;
  final VoidCallback onSaved;

  const QuestionEditorDialog({
    super.key,
    this.question,
    this.themeId,
    required this.onSaved,
  });

  @override
  State<QuestionEditorDialog> createState() => _QuestionEditorDialogState();
}

class _QuestionEditorDialogState extends State<QuestionEditorDialog> {
  final _formKey = GlobalKey<FormState>();

  late QuestionType _type;
  late TextEditingController _textController;
  late TextEditingController _placeholderController;
  late TextEditingController _maxLengthController;
  late TextEditingController _minController;
  late TextEditingController _maxController;
  late TextEditingController _orderController;
  late TextEditingController _minSelController;
  late TextEditingController _maxSelController;
  late bool _required;

  // Pour les types avec options
  final List<TextEditingController> _optionControllers = [];

  // Pour les labels d'échelle
  final Map<int, TextEditingController> _labelControllers = {};
  final List<int> _scaleValues = [];

  // Colonnes de tableau
  final List<_TableColumnDraft> _tableColumns = [];

  @override
  void initState() {
    super.initState();

    // Initialiser avec les valeurs existantes ou par défaut
    _type = widget.question?.type ?? QuestionType.text;
    _textController = TextEditingController(text: widget.question?.text ?? '');
    _placeholderController = TextEditingController(
      text: widget.question?.placeholder ?? '',
    );
    _maxLengthController = TextEditingController(
      text: widget.question?.maxLength?.toString() ?? '',
    );
    _minController = TextEditingController(
      text: widget.question?.min?.toString() ?? '',
    );
    _maxController = TextEditingController(
      text: widget.question?.max?.toString() ?? '',
    );
    _orderController = TextEditingController(
      text: widget.question?.order.toString() ?? '',
    );
    _minSelController = TextEditingController(
      text: widget.question?.minSelections?.toString() ?? '',
    );
    _maxSelController = TextEditingController(
      text: widget.question?.maxSelections?.toString() ?? '',
    );
    _required = widget.question?.required ?? false;

    // Initialiser les options
    if (widget.question?.options != null) {
      for (final option in widget.question!.options!) {
        _optionControllers.add(TextEditingController(text: option));
      }
    } else {
      _optionControllers.add(TextEditingController());
    }

    // Initialiser les labels pour l'échelle
    if (widget.question?.labels != null) {
      for (final entry in widget.question!.labels!.entries) {
        _labelControllers[entry.key] = TextEditingController(text: entry.value);
        _scaleValues.add(entry.key);
      }
    }

    // Si c'est une échelle mais qu'il n'y a pas de labels, ajouter les valeurs min/max
    if (_type == QuestionType.scale && _scaleValues.isEmpty) {
      final min = (widget.question?.min ?? 1).toInt();
      final max = (widget.question?.max ?? 5).toInt();
      for (int i = min; i <= max; i++) {
        _scaleValues.add(i);
        _labelControllers[i] = TextEditingController();
      }
    }

    // Initialiser les colonnes de tableau si présentes
    if (widget.question?.columns != null) {
      for (final column in widget.question!.columns!) {
        _tableColumns.add(
          _TableColumnDraft(
            name: column.name,
            type: column.type,
            options: column.options ?? const <String>[],
            required: column.required,
          ),
        );
      }
    } else {
      _tableColumns.add(
        _TableColumnDraft(name: 'Colonne 1', type: QuestionType.text),
      );
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _placeholderController.dispose();
    _maxLengthController.dispose();
    _minController.dispose();
    _maxController.dispose();
    _orderController.dispose();
    _minSelController.dispose();
    _maxSelController.dispose();
    for (final controller in _optionControllers) {
      controller.dispose();
    }
    for (final controller in _labelControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.question == null;
    final hasTheme = widget.themeId != null || widget.question != null;

    return AlertDialog(
      title: Text(isNew ? 'Ajouter une Question' : 'Éditer la Question'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Type de question
              DropdownButtonFormField<QuestionType>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Type *'),
                items: QuestionType.values.map((type) {
                  return DropdownMenuItem<QuestionType>(
                    value: type,
                    child: Text(_getTypeLabel(type)),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() => _type = value!);
                },
              ),
              const SizedBox(height: 12),

              // Texte de la question
              TextFormField(
                controller: _textController,
                decoration: const InputDecoration(
                  labelText: 'Texte *',
                  hintText:
                      'Ex: Sur quels équipements vous sentez-vous à l\'aise ?',
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Le texte est obligatoire';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Options pour les types qui en nécessitent
              if (_needsOptions(_type)) ...[
                const Text(
                  'Options',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ..._optionControllers.asMap().entries.map((entry) {
                  final index = entry.key;
                  final controller = entry.value;
                  return Padding(
                    key: Key('option_$index'),
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: controller,
                            decoration: InputDecoration(
                              labelText: 'Option ${index + 1}',
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, size: 20),
                          onPressed: () {
                            setState(() {
                              controller.dispose();
                              _optionControllers.removeAt(index);
                            });
                          },
                        ),
                      ],
                    ),
                  );
                }),
                TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Ajouter une option'),
                  onPressed: () {
                    setState(() {
                      _optionControllers.add(TextEditingController());
                    });
                  },
                ),
                const SizedBox(height: 12),

                // Nombre de réponses autorisées (choix multiple / cases à cocher)
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _minSelController,
                        decoration: const InputDecoration(
                          labelText: 'Sélections min',
                          hintText: 'Ex: 0',
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _maxSelController,
                        decoration: const InputDecoration(
                          labelText: 'Sélections max',
                          hintText: '0 = illimité',
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],

              // Paramètres pour l'échelle ou la notation
              if (_type == QuestionType.scale ||
                  _type == QuestionType.rating) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _minController,
                        decoration: const InputDecoration(
                          labelText: 'Valeur min',
                          hintText: '1',
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _maxController,
                        decoration: const InputDecoration(
                          labelText: 'Valeur max',
                          hintText: '5',
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Labels pour l\'échelle',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _scaleValues.map((value) {
                    final controller = _labelControllers[value]!;
                    return SizedBox(
                      key: Key('scale_label_$value'),
                      width: 120,
                      child: TextFormField(
                        controller: controller,
                        decoration: InputDecoration(
                          labelText: value.toString(),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
              ],

              // Placeholder pour text
              if (_type == QuestionType.text) ...[
                TextFormField(
                  controller: _placeholderController,
                  decoration: const InputDecoration(
                    labelText: 'Placeholder',
                    hintText: 'Ex: Entrer votre réponse ici...',
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Max length pour text
              if (_type == QuestionType.text) ...[
                TextFormField(
                  controller: _maxLengthController,
                  decoration: const InputDecoration(
                    labelText: 'Longueur max',
                    hintText: 'Ex: 500',
                  ),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 12),
              ],

              // Ordre
              TextFormField(
                controller: _orderController,
                decoration: const InputDecoration(
                  labelText: 'Ordre',
                  hintText: 'Position dans le thème',
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),

              // Obligatoire
              SwitchListTile(
                title: const Text('Obligatoire'),
                value: _required,
                onChanged: (value) => setState(() => _required = value),
              ),

              // Configuration des colonnes pour les questions de type tableau
              if (_type == QuestionType.table) ...[
                const Text(
                  'Colonnes du tableau',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                if (_tableColumns.isEmpty)
                  const Text('Aucune colonne configurée'),
                ..._tableColumns.asMap().entries.map((entry) {
                  final index = entry.key;
                  final column = entry.value;

                  if (needsColumnOptions(column.type) &&
                      column.options.isEmpty) {
                    column.options.add(TextEditingController());
                  }

                  return Card(
                    key: Key('table_column_$index'),
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: column.name,
                                  decoration: const InputDecoration(
                                    labelText: 'Nom de la colonne',
                                    border: OutlineInputBorder(),
                                  ),
                                  validator: (value) =>
                                      value == null || value.trim().isEmpty
                                      ? 'Nom requis'
                                      : null,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Supprimer la colonne',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () {
                                  setState(() {
                                    column.dispose();
                                    _tableColumns.removeAt(index);
                                  });
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<QuestionType>(
                            initialValue: column.type,
                            decoration: const InputDecoration(
                              labelText: 'Type de colonne',
                              border: OutlineInputBorder(),
                            ),
                            items: QuestionType.values
                                .map(
                                  (type) => DropdownMenuItem<QuestionType>(
                                    value: type,
                                    child: Text(_getTypeLabel(type)),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() {
                                column.type = value;
                                if (needsColumnOptions(value) &&
                                    column.options.isEmpty) {
                                  column.options.add(TextEditingController());
                                }
                              });
                            },
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Colonne obligatoire'),
                            value: column.required,
                            onChanged: (value) {
                              setState(() => column.required = value);
                            },
                          ),
                          if (needsColumnOptions(column.type)) ...[
                            const Text('Choix disponibles'),
                            ...column.options.asMap().entries.map((
                              optionEntry,
                            ) {
                              final optionIndex = optionEntry.key;
                              final optionController = optionEntry.value;
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller: optionController,
                                        decoration: InputDecoration(
                                          labelText: 'Choix ${optionIndex + 1}',
                                          border: const OutlineInputBorder(),
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Supprimer le choix',
                                      icon: const Icon(Icons.delete_outline),
                                      onPressed: () {
                                        setState(() {
                                          optionController.dispose();
                                          column.options.removeAt(optionIndex);
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              );
                            }),
                            TextButton.icon(
                              onPressed: () {
                                setState(() {
                                  column.options.add(TextEditingController());
                                });
                              },
                              icon: const Icon(Icons.add),
                              label: const Text('Ajouter un choix'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _tableColumns.add(
                        _TableColumnDraft(name: '', type: QuestionType.text),
                      );
                    });
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Ajouter une colonne'),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        ElevatedButton(
          onPressed: () async {
            if (!_formKey.currentState!.validate()) return;

            if (_needsOptions(_type) && _optionControllers.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Veuillez ajouter au moins une option'),
                  backgroundColor: Colors.red,
                ),
              );
              return;
            }

            final service = Provider.of<AssessmentStructureService>(
              context,
              listen: false,
            );

            try {
              // Collecter les options
              final options = _optionControllers
                  .map((c) => c.text)
                  .where((text) => text.isNotEmpty)
                  .toList();

              // Collecter les labels pour l'échelle
              Map<int, String>? labels;
              if (_type == QuestionType.scale) {
                labels = {};
                for (final value in _scaleValues) {
                  final controller = _labelControllers[value];
                  if (controller != null && controller.text.isNotEmpty) {
                    labels[value] = controller.text;
                  }
                }
              }

              // Créer ou mettre à jour la question
              if (isNew) {
                if (!hasTheme) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Aucun thème sélectionné'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }

                await service.addQuestion(
                  themeId: widget.themeId!,
                  text: _textController.text,
                  type: _type,
                  required: _required,
                  order: _orderController.text.isNotEmpty
                      ? int.parse(_orderController.text)
                      : null,
                  options: options.isNotEmpty ? options : null,
                  min: _minController.text.isNotEmpty
                      ? num.parse(_minController.text)
                      : null,
                  max: _maxController.text.isNotEmpty
                      ? num.parse(_maxController.text)
                      : null,
                  labels: labels?.isNotEmpty == true ? labels : null,
                  placeholder: _placeholderController.text.isNotEmpty
                      ? _placeholderController.text
                      : null,
                  maxLength: _maxLengthController.text.isNotEmpty
                      ? int.parse(_maxLengthController.text)
                      : null,
                  minSelections: _selectionsFrom(_minSelController),
                  maxSelections: _selectionsFrom(_maxSelController),
                  columns: _tableColumns.map((column) {
                    return TableColumn(
                      name: column.name.text,
                      type: column.type,
                      options: column.options
                          .map((option) => option.text)
                          .toList(),
                      required: column.required,
                    );
                  }).toList(),
                );
              } else {
                List<TableColumn>? tableColumns;
                if (_type == QuestionType.table) {
                  if (_tableColumns.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Veuillez ajouter au moins une colonne'),
                        backgroundColor: Colors.red,
                      ),
                    );
                    return;
                  }

                  tableColumns = [];
                  for (final column in _tableColumns) {
                    final name = column.name.text.trim();
                    if (name.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Toutes les colonnes doivent avoir un nom',
                          ),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return;
                    }

                    final options = needsColumnOptions(column.type)
                        ? column.options
                              .map((option) => option.text.trim())
                              .where((option) => option.isNotEmpty)
                              .toList()
                        : null;
                    if (needsColumnOptions(column.type) &&
                        (options == null || options.isEmpty)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Chaque colonne à choix doit avoir au moins une option',
                          ),
                          backgroundColor: Colors.red,
                        ),
                      );
                      return;
                    }

                    tableColumns.add(
                      TableColumn(
                        name: name,
                        type: column.type,
                        options: options,
                        required: column.required,
                      ),
                    );
                  }
                }

                await service.updateQuestion(
                  questionId: widget.question!.id,
                  text: _textController.text,
                  type: _type,
                  required: _required,
                  order: _orderController.text.isNotEmpty
                      ? int.parse(_orderController.text)
                      : null,
                  options: options.isNotEmpty ? options : null,
                  min: _minController.text.isNotEmpty
                      ? num.parse(_minController.text)
                      : null,
                  max: _maxController.text.isNotEmpty
                      ? num.parse(_maxController.text)
                      : null,
                  labels: labels?.isNotEmpty == true ? labels : null,
                  placeholder: _placeholderController.text.isNotEmpty
                      ? _placeholderController.text
                      : null,
                  maxLength: _maxLengthController.text.isNotEmpty
                      ? int.parse(_maxLengthController.text)
                      : null,
                  minSelections: _selectionsFrom(_minSelController),
                  maxSelections: _selectionsFrom(_maxSelController),
                  columns: tableColumns,
                );
              }

              widget.onSaved();
              if (mounted) Navigator.pop(context);
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Erreur: ${e.toString()}'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            }
          },
          child: Text(isNew ? 'Ajouter' : 'Enregistrer'),
        ),
      ],
    );
  }

  /// Obtenir le label pour un type de question
  String _getTypeLabel(QuestionType type) {
    return switch (type) {
      QuestionType.text => 'Texte libre',
      QuestionType.number => 'Nombre',
      QuestionType.boolean => 'Oui/Non',
      QuestionType.select => 'Choix unique',
      QuestionType.multiselect => 'Sélection multiple',
      QuestionType.checkbox => 'Cases à cocher',
      QuestionType.scale => 'Échelle',
      QuestionType.ranking => 'Classement',
      QuestionType.table => 'Tableau',
      QuestionType.date => 'Date',
      QuestionType.rating => 'Notation (étoiles)',
    };
  }

  /// Vérifier si le type nécessite des options
  /// Lit un nombre de sélections saisi (null si vide ou invalide).
  int? _selectionsFrom(TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return null;
    return int.tryParse(text);
  }

  bool _needsOptions(QuestionType type) {
    return switch (type) {
      QuestionType.select ||
      QuestionType.multiselect ||
      QuestionType.checkbox ||
      QuestionType.ranking => true,
      _ => false,
    };
  }

  bool needsColumnOptions(QuestionType type) {
    return type == QuestionType.select ||
        type == QuestionType.multiselect ||
        type == QuestionType.checkbox;
  }
}

class _TableColumnDraft {
  final TextEditingController name;
  QuestionType type;
  final List<TextEditingController> options;
  bool required;

  _TableColumnDraft({
    required String name,
    required this.type,
    List<String> options = const [],
    this.required = false,
  }) : name = TextEditingController(text: name),
       options = options
           .map((option) => TextEditingController(text: option))
           .toList();

  void dispose() {
    name.dispose();
    for (final controller in options) {
      controller.dispose();
    }
  }
}
