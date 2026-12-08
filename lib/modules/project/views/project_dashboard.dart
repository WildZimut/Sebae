import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/project.dart';
import '../models/project_analytics.dart';
import '../project_module.dart';
import '../services/project_service.dart';
import 'gantt_task_dialog.dart' show formatGanttDate;
import 'pricing_items_editor.dart' show formatEuro;
import 'project_detail.dart';

/// Tableau de bord et vue Kanban des projets.
class ProjectDashboard extends StatefulWidget {
  const ProjectDashboard({super.key});

  @override
  State<ProjectDashboard> createState() => _ProjectDashboardState();
}

class _ProjectDashboardState extends State<ProjectDashboard> {
  late final ProjectService _service;

  @override
  void initState() {
    super.initState();
    _service = ProjectModule.createProjectService();
    if (!_service.isLoaded && !_service.isLoading) {
      _service.init();
    }
  }

  void _open(String? id) {
    if (id == null || id.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProjectDetail(projectId: id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Suivi des projets'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.dashboard), text: 'Tableau de bord'),
              Tab(icon: Icon(Icons.view_kanban), text: 'Kanban'),
            ],
          ),
        ),
        body: Consumer<ProjectService>(
          builder: (context, service, _) {
            if (service.isLoading && service.projects.isEmpty) {
              return const Center(child: CircularProgressIndicator());
            }
            final projects = service.projects;
            return TabBarView(
              children: [
                _buildDashboard(projects),
                _buildKanban(projects),
              ],
            );
          },
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- Dashboard

  Widget _buildDashboard(List<Project> projects) {
    if (projects.isEmpty) {
      return const Center(child: Text('Aucun projet pour le moment.'));
    }
    final a = ProjectAnalytics.fromProjects(projects);
    final maxStatus = a.byStatus.values.fold<int>(1, math.max);
    final ivEntries = a.amountByIv.entries.toList()
      ..sort((x, y) => y.value.compareTo(x.value));
    final maxIv = ivEntries.isEmpty ? 1.0 : ivEntries.first.value;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _kpi('Projets', '${a.total}', Icons.folder),
            _kpi(
              'En retard',
              '${a.overdueProjects.length}',
              Icons.warning_amber,
              color: a.overdueProjects.isEmpty ? null : Colors.red,
            ),
            _kpi(
              'Tâches en retard',
              '${a.overdueTasks}',
              Icons.schedule,
              color: a.overdueTasks == 0 ? null : Colors.orange,
            ),
            _kpi('Chiffrage cumulé TTC', formatEuro(a.totalAmount), Icons.euro),
          ],
        ),
        const SizedBox(height: 20),
        _title('Projets par statut'),
        for (final s in ProjectStatus.values)
          _barRow(
            ProjectStatusExtension(s).name,
            (a.byStatus[s] ?? 0).toDouble(),
            maxStatus.toDouble(),
            '${a.byStatus[s] ?? 0}',
            Color(s.colorValue),
          ),
        const SizedBox(height: 20),
        _title('Chiffrage par IV (TTC)'),
        if (ivEntries.isEmpty) const Text('Aucun chiffrage renseigné.'),
        for (final e in ivEntries)
          _barRow(e.key, e.value, maxIv, formatEuro(e.value), Colors.blueGrey),
        const SizedBox(height: 20),
        _title('Projets en retard'),
        if (a.overdueProjects.isEmpty) const Text('Aucun projet en retard.'),
        for (final p in a.overdueProjects)
          ListTile(
            dense: true,
            leading: const Icon(Icons.warning_amber, color: Colors.red),
            title: Text(p.displayName ?? p.affairName ?? '(sans nom)'),
            subtitle: Text('Fin prévue le ${formatGanttDate(p.endDate)}'),
            onTap: () => _open(p.id),
          ),
        const SizedBox(height: 20),
        _title('Échéances des 30 prochains jours'),
        if (a.upcoming.isEmpty) const Text('Aucune échéance proche.'),
        for (final d in a.upcoming)
          ListTile(
            dense: true,
            leading: Icon(d.taskName == null ? Icons.flag : Icons.task_alt),
            title: Text(d.taskName == null
                ? d.projectName
                : '${d.taskName} — ${d.projectName}'),
            subtitle: Text(formatGanttDate(d.date)),
            onTap: () => _open(d.projectId),
          ),
      ],
    );
  }

  Widget _title(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
  );

  Widget _kpi(String label, String value, IconData icon, {Color? color}) {
    return SizedBox(
      width: 190,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                    Text(label, style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _barRow(String label, double value, double max, String text, Color color) {
    final factor = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 170,
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: factor,
                minHeight: 14,
                color: color,
                backgroundColor: Colors.grey.shade200,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 96, child: Text(text, textAlign: TextAlign.right)),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------- Kanban

  Widget _buildKanban(List<Project> projects) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final s in ProjectStatus.values)
            _kanbanColumn(
              s,
              projects.where((p) => (p.status ?? ProjectStatus.draft) == s).toList(),
            ),
        ],
      ),
    );
  }

  Widget _kanbanColumn(ProjectStatus status, List<Project> items) {
    return DragTarget<Project>(
      onWillAcceptWithDetails: (d) => d.data.status != status,
      onAcceptWithDetails: (d) => _move(d.data, status),
      builder: (context, candidate, _) {
        return Container(
          width: 250,
          margin: const EdgeInsets.only(right: 12),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: candidate.isNotEmpty ? Colors.blue.shade50 : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8),
            border: Border(top: BorderSide(color: Color(status.colorValue), width: 3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '${ProjectStatusExtension(status).name} (${items.length})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              if (items.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text('—', textAlign: TextAlign.center),
                ),
              for (final p in items) _kanbanCard(p),
            ],
          ),
        );
      },
    );
  }

  Widget _kanbanCard(Project p) {
    final overdue = isProjectOverdue(p);
    final card = Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => _open(p.id),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.displayName ?? p.affairName ?? '(sans nom)',
                style: const TextStyle(fontWeight: FontWeight.w600),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if ((p.clientName ?? '').isNotEmpty)
                Text(p.clientName!, style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 6),
              Row(
                children: [
                  if (p.endDate != null)
                    Text(
                      formatGanttDate(p.endDate),
                      style: TextStyle(
                        fontSize: 11,
                        color: overdue ? Colors.red : Colors.black54,
                        fontWeight: overdue ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  if (overdue)
                    const Padding(
                      padding: EdgeInsets.only(left: 4),
                      child: Icon(Icons.warning_amber, size: 14, color: Colors.red),
                    ),
                  const Spacer(),
                  if (p.priority != null)
                    Text(
                      ProjectPriorityExtension(p.priority!).name,
                      style: const TextStyle(fontSize: 11),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return LongPressDraggable<Project>(
      data: p,
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(width: 230, child: card),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: card),
      child: card,
    );
  }

  Future<void> _move(Project p, ProjectStatus status) async {
    final id = p.id;
    if (id == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _service.updateProjectPartial(projectId: id, status: status);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Déplacement impossible : $e')));
    }
  }
}
