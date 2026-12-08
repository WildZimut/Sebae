import 'gantt_task.dart';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Incohérences du planning, sous forme de messages lisibles :
/// fin avant début, tâche qui démarre avant la fin d'une tâche dont elle
/// dépend, dépendance vers une tâche inexistante, boucle de dépendances.
List<String> ganttIssues(List<GanttTask> tasks) {
  final issues = <String>[];
  final byId = <String, GanttTask>{
    for (final t in tasks)
      if (t.id != null) t.id!: t,
  };
  String label(GanttTask t) => t.name ?? '(sans nom)';

  for (final t in tasks) {
    final s = t.startDate;
    final e = t.endDate;
    if (s != null && e != null && _day(e).isBefore(_day(s))) {
      issues.add('« ${label(t)} » se termine avant son début.');
    }
    for (final depId in t.dependencies ?? const <String>[]) {
      final dep = byId[depId];
      if (dep == null) {
        issues.add('« ${label(t)} » dépend d\'une tâche qui n\'existe plus.');
        continue;
      }
      final depEnd = dep.endDate ?? dep.startDate;
      // Une tâche peut démarrer le jour même où la précédente se termine.
      if (s != null && depEnd != null && _day(s).isBefore(_day(depEnd))) {
        issues.add(
          '« ${label(t)} » commence avant la fin de « ${label(dep)} ».',
        );
      }
    }
  }

  // Boucles de dépendances (parcours en profondeur)
  final state = <String, int>{}; // 1 = en cours, 2 = terminé
  var cycle = false;
  void visit(String id) {
    if (cycle) return;
    state[id] = 1;
    for (final d in byId[id]?.dependencies ?? const <String>[]) {
      if (!byId.containsKey(d)) continue;
      if (state[d] == 1) {
        cycle = true;
        return;
      }
      if (state[d] == null) visit(d);
    }
    state[id] = 2;
  }

  for (final id in byId.keys) {
    if (state[id] == null) visit(id);
  }
  if (cycle) issues.add('Les dépendances forment une boucle.');
  return issues;
}
