import 'package:flutter_test/flutter_test.dart';
import 'package:sebae/modules/project/models/gantt_task.dart';
import 'package:sebae/modules/project/models/pricing_proposal.dart';
import 'package:sebae/modules/project/views/gantt_chart_view.dart';

void main() {
  test('plage Gantt : marge de 2 jours autour des tâches datées', () {
    final range = GanttRange.fromTasks([
      GanttTask(id: 'a', name: 'A', startDate: DateTime(2026, 3, 10), endDate: DateTime(2026, 3, 12)),
      GanttTask(id: 'b', name: 'B', startDate: DateTime(2026, 3, 20), endDate: DateTime(2026, 3, 25)),
      GanttTask(id: 'c', name: 'Sans date'),
    ]);
    expect(range.start, DateTime(2026, 3, 8));
    expect(range.end, DateTime(2026, 3, 27));
    expect(range.days, 20);
  });

  test('plage Gantt : sans tâche datée, 30 jours depuis aujourd\'hui', () {
    final now = DateTime(2026, 5, 4, 15, 30);
    final range = GanttRange.fromTasks([GanttTask(id: 'c', name: 'x')], now: now);
    expect(range.start, DateTime(2026, 5, 4));
    expect(range.end, DateTime(2026, 6, 3));
  });

  test('chiffrage : totaux HT / TVA / TTC avec remise', () {
    const proposal = PricingProposal(items: [
      PricingItem(id: '1', name: 'Pompe', quantity: 2, unitPrice: 100, vatRate: 20, discount: 10),
      PricingItem(id: '2', name: 'Pose', quantity: 1, unitPrice: 50, vatRate: 10, discount: 0),
    ]);
    expect(proposal.totalExcludingVat, closeTo(230, 1e-9));
    expect(proposal.totalVat, closeTo(41, 1e-9));
    expect(proposal.totalIncludingVat, closeTo(271, 1e-9));
  });
}
