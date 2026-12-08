import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:sebae/modules/project/models/gantt_checks.dart';
import 'package:sebae/modules/project/models/gantt_task.dart';
import 'package:sebae/modules/project/models/pricing_proposal.dart';
import 'package:sebae/modules/project/models/project.dart';
import 'package:sebae/modules/project/services/project_service.dart';
import 'package:sebae/modules/project/views/project_pdf.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('incohérences du planning détectées', () {
    final a = GanttTask(id: 'a', name: 'A', startDate: DateTime(2026, 1, 1), endDate: DateTime(2026, 1, 10));
    final ok = GanttTask(id: 'b', name: 'B', startDate: DateTime(2026, 1, 10), endDate: DateTime(2026, 1, 12), dependencies: const ['a']);
    final early = GanttTask(id: 'c', name: 'C', startDate: DateTime(2026, 1, 5), endDate: DateTime(2026, 1, 8), dependencies: const ['a']);
    final reversed = GanttTask(id: 'd', name: 'D', startDate: DateTime(2026, 2, 5), endDate: DateTime(2026, 2, 1));
    final orphan = GanttTask(id: 'e', name: 'E', startDate: DateTime(2026, 3, 1), endDate: DateTime(2026, 3, 2), dependencies: const ['zzz']);

    expect(ganttIssues([a, ok]), isEmpty);
    final issues = ganttIssues([a, early, reversed, orphan]);
    expect(issues.length, 3);
    expect(issues.any((i) => i.contains('commence avant la fin')), isTrue);
    expect(issues.any((i) => i.contains('se termine avant son début')), isTrue);
    expect(issues.any((i) => i.contains('n\'existe plus')), isTrue);

    final x = GanttTask(id: 'x', name: 'X', dependencies: const ['y']);
    final y = GanttTask(id: 'y', name: 'Y', dependencies: const ['x']);
    expect(ganttIssues([x, y]).any((i) => i.contains('boucle')), isTrue);
  });

  Project sample() => Project.empty(iv: 'Alice', client: 'ACME', affairName: 'Pompe "N°1"').copyWith(
    pricingProposal: const PricingProposal(
      validityDays: 45,
      paymentTerms: ['30 jours fin de mois'],
      items: [
        PricingItem(id: '1', name: 'Pompe; type "A"', quantity: 2, unitPrice: 100, vatRate: 20, discount: 10),
      ],
    ),
  );

  test('CSV du chiffrage : séparateur, guillemets et virgule décimale', () {
    final csv = pricingCsv(sample());
    final lines = csv.split('\r\n');
    expect(lines.length, 2);
    expect(lines[1], contains('"Pompe; type ""A"""'));
    expect(lines[1], contains('"180,00"'));
    expect(lines[1], contains('"216,00"'));
  });

  test('les PDF fiche et offre se génèrent', () async {
    final p = sample();
    final sheet = await buildProjectPdf(p);
    final offer = await buildOfferPdf(p, now: DateTime(2026, 6, 1));
    expect(String.fromCharCodes(sheet.take(4)), '%PDF');
    expect(String.fromCharCodes(offer.take(4)), '%PDF');
  });

  test('duplication : nouveau projet brouillon, planning remis à zéro', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final dir = await Directory.systemTemp.createTemp('sebae_dup_');
    Hive.init(dir.path);
    try {
      final service = ProjectService();
      await service.init();
      final created = await service.createProject(iv: 'IV', client: 'C', affairName: 'Original', projectNumber: 'P-1');
      await service.updateProjectPartial(
        projectId: created.id!,
        status: ProjectStatus.completed,
        ganttTasks: [
          GanttTask(id: 't', name: 'T', startDate: DateTime(2026, 1, 1), endDate: DateTime(2026, 1, 5), status: TaskStatus.completed, completionPercentage: 100),
        ],
      );
      final copy = await service.duplicateProject(created.id!);
      expect(copy.id, isNot(created.id));
      expect(copy.affairName, 'Original (copie)');
      expect(copy.identification.projectNumber, isNull);
      expect(copy.status, ProjectStatus.draft);
      expect(copy.actualEndDate, isNull);
      expect(copy.ganttTasks!.single.status, TaskStatus.notStarted);
      expect(copy.ganttTasks!.single.completionPercentage, 0);
      expect(service.projects.length, 2);
    } finally {
      await Hive.close();
      try {
        await dir.delete(recursive: true);
      } on FileSystemException {
        // sans importance
      }
    }
  });
}
