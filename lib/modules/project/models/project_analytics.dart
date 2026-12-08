import 'gantt_task.dart';
import 'project.dart';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Échéance à venir (projet ou tâche)
class Deadline {
  final String projectId;
  final String projectName;
  final String? taskName;
  final DateTime date;
  const Deadline({
    required this.projectId,
    required this.projectName,
    required this.date,
    this.taskName,
  });
}

/// Un projet est « clos » s'il est terminé, annulé ou archivé.
bool isProjectClosed(Project p) =>
    p.status == ProjectStatus.completed ||
    p.status == ProjectStatus.cancelled ||
    p.status == ProjectStatus.archived;

/// Projet en retard : date de fin prévue dépassée et projet non clos.
bool isProjectOverdue(Project p, {DateTime? now}) {
  final end = p.endDate;
  if (end == null || isProjectClosed(p)) return false;
  return _day(end).isBefore(_day(now ?? DateTime.now()));
}

bool _taskOpen(GanttTask t) =>
    t.status != TaskStatus.completed && t.status != TaskStatus.cancelled;

/// Indicateurs agrégés pour le tableau de bord.
class ProjectAnalytics {
  final int total;
  final Map<ProjectStatus, int> byStatus;
  final List<Project> overdueProjects;
  final int overdueTasks;
  final List<Deadline> upcoming;
  final Map<String, double> amountByIv;
  final double totalAmount;

  const ProjectAnalytics({
    required this.total,
    required this.byStatus,
    required this.overdueProjects,
    required this.overdueTasks,
    required this.upcoming,
    required this.amountByIv,
    required this.totalAmount,
  });

  factory ProjectAnalytics.fromProjects(
    List<Project> projects, {
    DateTime? now,
    int horizonDays = 30,
  }) {
    final today = _day(now ?? DateTime.now());
    final limit = today.add(Duration(days: horizonDays));
    final byStatus = {for (final s in ProjectStatus.values) s: 0};
    final overdue = <Project>[];
    final upcoming = <Deadline>[];
    final amountByIv = <String, double>{};
    var overdueTasks = 0;
    var totalAmount = 0.0;

    for (final p in projects) {
      final status = p.status ?? ProjectStatus.draft;
      byStatus[status] = (byStatus[status] ?? 0) + 1;
      if (isProjectOverdue(p, now: today)) overdue.add(p);

      final amount = p.totalProposalAmount ?? 0;
      if (amount > 0 && p.status != ProjectStatus.cancelled) {
        final iv = (p.ivName ?? '').trim().isEmpty ? 'Non renseigné' : p.ivName!.trim();
        amountByIv[iv] = (amountByIv[iv] ?? 0) + amount;
        totalAmount += amount;
      }

      if (isProjectClosed(p)) continue;
      final name = p.displayName ?? p.affairName ?? '(sans nom)';
      final id = p.id ?? '';
      final end = p.endDate;
      if (end != null) {
        final d = _day(end);
        if (!d.isBefore(today) && !d.isAfter(limit)) {
          upcoming.add(Deadline(projectId: id, projectName: name, date: d));
        }
      }
      for (final t in p.ganttTasks ?? const <GanttTask>[]) {
        if (!_taskOpen(t) || t.endDate == null) continue;
        final d = _day(t.endDate!);
        if (d.isBefore(today)) {
          overdueTasks++;
        } else if (!d.isAfter(limit)) {
          upcoming.add(Deadline(
            projectId: id,
            projectName: name,
            taskName: t.name,
            date: d,
          ));
        }
      }
    }
    upcoming.sort((a, b) => a.date.compareTo(b.date));
    return ProjectAnalytics(
      total: projects.length,
      byStatus: byStatus,
      overdueProjects: overdue,
      overdueTasks: overdueTasks,
      upcoming: upcoming,
      amountByIv: amountByIv,
      totalAmount: totalAmount,
    );
  }
}
