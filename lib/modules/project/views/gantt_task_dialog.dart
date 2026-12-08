import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/gantt_task.dart';

String formatGanttDate(DateTime? d) {
  if (d == null) return '—';
  final dd = d.day.toString().padLeft(2, '0');
  final mm = d.month.toString().padLeft(2, '0');
  return '$dd/$mm/${d.year}';
}

/// Boîte de dialogue d'ajout / édition d'une tâche GANTT.
/// Retourne la tâche créée ou modifiée, ou null si annulé.
Future<GanttTask?> showGanttTaskDialog(
  BuildContext context, {
  GanttTask? task,
  required List<GanttTask> others,
  required int position,
}) {
  return showDialog<GanttTask>(
    context: context,
    builder: (_) => _GanttTaskDialog(task: task, others: others, position: position),
  );
}

class _GanttTaskDialog extends StatefulWidget {
  final GanttTask? task;
  final List<GanttTask> others;
  final int position;

  const _GanttTaskDialog({
    required this.task,
    required this.others,
    required this.position,
  });

  @override
  State<_GanttTaskDialog> createState() => _GanttTaskDialogState();
}

class _GanttTaskDialogState extends State<_GanttTaskDialog> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _assignee;
  late DateTime _start;
  late DateTime _end;
  late TaskStatus _status;
  late int _completion;
  late bool _milestone;
  late Set<String> _dependencies;
  String? _error;

  @override
  void initState() {
    super.initState();
    final t = widget.task;
    final today = DateTime.now();
    final base = DateTime(today.year, today.month, today.day);
    _name = TextEditingController(text: t?.name ?? '');
    _description = TextEditingController(text: t?.description ?? '');
    _assignee = TextEditingController(text: t?.assignee ?? '');
    _start = t?.startDate ?? base;
    _end = t?.endDate ?? base.add(const Duration(days: 7));
    _status = t?.status ?? TaskStatus.notStarted;
    _completion = (t?.completionPercentage ?? 0).clamp(0, 100);
    _milestone = t?.isMilestone ?? false;
    _dependencies = {...(t?.dependencies ?? const <String>[])};
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _assignee.dispose();
    super.dispose();
  }

  Future<void> _pick(bool isStart) async {
    final initial = isStart ? _start : _end;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: isStart ? 'Date de début' : 'Date de fin',
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _start = picked;
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = picked;
        if (_end.isBefore(_start)) _start = _end;
      }
    });
  }

  void _setStatus(TaskStatus s) {
    _status = s;
    if (s == TaskStatus.completed) _completion = 100;
    if (s == TaskStatus.notStarted) _completion = 0;
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Le nom est obligatoire');
      return;
    }
    final existing = widget.task;
    final validDeps = widget.others.map((o) => o.id).whereType<String>().toSet();
    final result = GanttTask(
      id: existing?.id ?? const Uuid().v4(),
      name: name,
      description: _description.text.trim().isEmpty ? null : _description.text.trim(),
      startDate: _start,
      endDate: _milestone ? _start : _end,
      status: _status,
      completionPercentage: _completion,
      assignee: _assignee.text.trim().isEmpty ? null : _assignee.text.trim(),
      category: existing?.category,
      color: existing?.color,
      dependencies: _dependencies.where(validDeps.contains).toList(),
      children: existing?.children,
      position: existing?.position ?? widget.position,
      isMilestone: _milestone,
      actualStartDate: existing?.actualStartDate,
      actualEndDate: existing?.actualEndDate,
    );
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.task == null ? 'Nouvelle tâche' : 'Modifier la tâche'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Nom de la tâche *',
                  errorText: _error,
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _description,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _assignee,
                decoration: const InputDecoration(labelText: 'Responsable'),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Jalon (sans durée)'),
                value: _milestone,
                onChanged: (v) => setState(() => _milestone = v),
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.event, size: 16),
                      onPressed: () => _pick(true),
                      label: Text('Début : ${formatGanttDate(_start)}'),
                    ),
                  ),
                  if (!_milestone) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.event_available, size: 16),
                        onPressed: () => _pick(false),
                        label: Text('Fin : ${formatGanttDate(_end)}'),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<TaskStatus>(
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Statut'),
                items: TaskStatus.values
                    .map((s) => DropdownMenuItem(value: s, child: Text(TaskStatusExtension(s).name)))
                    .toList(),
                onChanged: (s) {
                  if (s != null) setState(() => _setStatus(s));
                },
              ),
              const SizedBox(height: 8),
              Text('Avancement : $_completion %'),
              Slider(
                value: _completion.toDouble(),
                min: 0,
                max: 100,
                divisions: 20,
                label: '$_completion %',
                onChanged: (v) => setState(() {
                  _completion = v.round();
                  if (_completion >= 100) {
                    _status = TaskStatus.completed;
                  } else if (_completion > 0 &&
                      (_status == TaskStatus.notStarted ||
                          _status == TaskStatus.completed)) {
                    _status = TaskStatus.inProgress;
                  }
                }),
              ),
              if (widget.others.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text('Dépend de :'),
                Wrap(
                  spacing: 8,
                  children: widget.others.where((o) => o.id != null).map((o) {
                    final selected = _dependencies.contains(o.id);
                    return FilterChip(
                      label: Text(o.name ?? '(sans nom)'),
                      selected: selected,
                      onSelected: (v) => setState(() {
                        if (v) {
                          _dependencies.add(o.id!);
                        } else {
                          _dependencies.remove(o.id);
                        }
                      }),
                    );
                  }).toList(),
                ),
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
          onPressed: _submit,
          child: Text(widget.task == null ? 'Ajouter' : 'Enregistrer'),
        ),
      ],
    );
  }
}
