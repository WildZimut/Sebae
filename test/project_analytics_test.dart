import 'package:flutter_test/flutter_test.dart';
import 'package:sebae/modules/project/models/gantt_task.dart';
import 'package:sebae/modules/project/models/pricing_proposal.dart';
import 'package:sebae/modules/project/models/project.dart';
import 'package:sebae/modules/project/models/project_analytics.dart';

Project _project(
  String id,
  String iv, {
  ProjectStatus status = ProjectStatus.inProgress,
  DateTime? end,
  List<GanttTask>? tasks,
  double price = 0,
}) {
  final base = Project.empty(iv: iv, client: 'Client', affairName: 'Affaire $id');
  return base.copyWith(
    id: id,
    status: status,
    endDate: end,
    ganttTasks: tasks,
    pricingProposal: price > 0
        ? PricingProposal(items: [
            PricingItem(id: 'i$id', name: 'x', quantity: 1, unitPrice: price, vatRate: 0, discount: 0),
          ])
        : null,
  );
}

void main() {
  final now = DateTime(2026, 6, 15);

  test('retard : fin dépassée et projet non clos uniquement', () {
    expect(isProjectOverdue(_project('1', 'A', end: DateTime(2026, 6, 1)), now: now), isTrue);
    expect(isProjectOverdue(_project('2', 'A', end: DateTime(2026, 6, 15)), now: now), isFalse);
    expect(
      isProjectOverdue(_project('3', 'A', end: DateTime(2026, 6, 1), status: ProjectStatus.completed), now: now),
      isFalse,
    );
    expect(isProjectOverdue(_project('4', 'A'), now: now), isFalse);
  });

  test('agrégats : statuts, retards, échéances et chiffrage par IV', () {
    final projects = [
      _project('1', 'Alice', end: DateTime(2026, 6, 1), price: 1000),
      _project(
        '2',
        'Alice',
        end: DateTime(2026, 7, 1),
        price: 500,
        tasks: [
          GanttTask(id: 't1', name: 'Passée', startDate: DateTime(2026, 6, 1), endDate: DateTime(2026, 6, 10), status: TaskStatus.inProgress),
          GanttTask(id: 't2', name: 'Proche', startDate: DateTime(2026, 6, 16), endDate: DateTime(2026, 6, 20), status: TaskStatus.notStarted),
          GanttTask(id: 't3', name: 'Finie', startDate: DateTime(2026, 6, 1), endDate: DateTime(2026, 6, 5), status: TaskStatus.completed),
        ],
      ),
      _project('3', 'Bob', status: ProjectStatus.cancelled, price: 9999),
      _project('4', 'Bob', status: ProjectStatus.draft, price: 200),
    ];
    final a = ProjectAnalytics.fromProjects(projects, now: now);
    expect(a.total, 4);
    expect(a.byStatus[ProjectStatus.inProgress], 2);
    expect(a.byStatus[ProjectStatus.cancelled], 1);
    expect(a.overdueProjects.map((p) => p.id), ['1']);
    expect(a.overdueTasks, 1);
    expect(a.upcoming.map((d) => d.taskName), ['Proche', null]);
    expect(a.amountByIv['Alice'], 1500);
    expect(a.amountByIv['Bob'], 200);
    expect(a.totalAmount, 1700);
  });
}
