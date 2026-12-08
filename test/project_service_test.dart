import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:sebae/modules/project/models/project.dart';
import 'package:sebae/modules/project/models/project_identification.dart';
import 'package:sebae/modules/project/services/project_adapters.dart';
import 'package:sebae/modules/project/services/project_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _box = 'project_projects';

late Directory _dir;

Future<ProjectService> _open() async {
  final service = ProjectService();
  await service.init();
  return service;
}

Future<void> _reopenHive() async {
  await Hive.close();
  Hive.init(_dir.path);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    _dir = await Directory.systemTemp.createTemp('sebae_projects_');
    await _reopenHive();
  });

  tearDown(() async {
    await Hive.close();
    try {
      await _dir.delete(recursive: true);
    } on FileSystemException {
      // Dossier temporaire : sans importance.
    }
  });

  test('un projet créé a un identifiant et une date, et survit au rechargement',
      () async {
    final service = await _open();
    final project = await service.createProject(
      iv: 'IV', client: 'Client', affairName: 'Affaire',
    );
    expect(project.id, isNotEmpty);
    expect(project.createdDate, isNotNull);

    await _reopenHive();
    final reloaded = await _open();
    expect(reloaded.projects.single.id, project.id);
    expect(Hive.box<Project>(_box).keys.single, project.id);
  });

  test('modifier un projet ne touche pas les autres', () async {
    final service = await _open();
    final first = await service.createProject(iv: 'a', client: 'a', affairName: 'Première');
    final second = await service.createProject(iv: 'b', client: 'b', affairName: 'Seconde');

    await service.updateProject(first.copyWith(objective: 'Objectif'));
    await _reopenHive();
    final reloaded = await _open();

    expect(reloaded.getProject(first.id!)!.objective, 'Objectif');
    expect(reloaded.getProject(second.id!)!.objective, isNot('Objectif'));
    expect(reloaded.getProject(second.id!)!.affairName, 'Seconde');
    expect(reloaded.projectCount, 2);
  });

  test('les anciens projets sans identifiant sont réparés sans perte', () async {
    registerProjectAdapters();
    final box = await Hive.openBox<Project>(_box);
    for (final name in ['A', 'B', 'C']) {
      await box.add(Project(
        identification: ProjectIdentification(iv: 'iv', client: 'c', affairName: name),
      ));
    }
    await _reopenHive();

    final service = await _open();
    expect(service.projectCount, 3);
    final ids = service.projects.map((p) => p.id).toSet();
    expect(ids.length, 3);
    expect(ids.contains(null), isFalse);
    expect(service.projects.every((p) => p.createdDate != null), isTrue);
    expect(Hive.box<Project>(_box).keys.toSet(), ids);
    expect(service.projects.map((p) => p.affairName).toSet(), {'A', 'B', 'C'});
  });

  test('supprimer un projet conserve ses fichiers sauf demande contraire',
      () async {
    final service = await _open();
    final keep = Directory('${_dir.path}/garde')..createSync();
    final drop = Directory('${_dir.path}/efface')..createSync();
    File('${keep.path}/devis.pdf').writeAsStringSync('x');
    File('${drop.path}/devis.pdf').writeAsStringSync('x');

    var p1 = await service.createProject(iv: 'a', client: 'a', affairName: 'Garde');
    p1 = await service.updateProject(p1.copyWith(folderPaths: {'root': keep.path}));
    var p2 = await service.createProject(iv: 'a', client: 'a', affairName: 'Efface');
    p2 = await service.updateProject(p2.copyWith(folderPaths: {'root': drop.path}));

    expect(await service.deleteProject(p1.id!), isTrue);
    expect(await service.deleteProject(p2.id!, deleteFiles: true), isTrue);
    expect(keep.existsSync(), isTrue);
    expect(drop.existsSync(), isFalse);
    expect(service.projectCount, 0);
  });

  test('les statistiques sans projet ne donnent pas NaN', () async {
    final service = await _open();
    expect(service.getStatistics()['completionPercentage'], 0.0);
  });

  test('un import ne remplace ni ne duplique un projet existant', () async {
    final service = await _open();
    final project = await service.createProject(iv: 'a', client: 'a', affairName: 'Original');
    final exported = service.exportProject(project.id!);

    final copy = await service.importProject(exported);
    expect(copy.id, isNot(project.id));
    expect(service.projectCount, 2);

    await expectLater(service.importMultipleProjects('[1, 2]'), throwsFormatException);
    await expectLater(service.importProject(jsonEncode([1])), throwsFormatException);
    expect(service.projectCount, 2);
  });

  test('un champ peut être vidé explicitement', () async {
    final service = await _open();
    final project = await service.createProject(
      iv: 'a', client: 'a', affairName: 'x', objective: 'À effacer',
    );
    final updated = await service.updateProjectPartial(
      projectId: project.id!,
      clearFields: {'objective'},
    );
    expect(updated.objective, isEmpty);
    expect(updated.id, project.id);
  });

  test('historique des statuts et dates réelles', () async {
    final service = await _open();
    final p = await service.createProject(iv: 'IV', client: 'C', affairName: 'A');
    expect(service.getProject(p.id!)!.statusHistory!.map((h) => h.status),
        [ProjectStatus.draft]);

    await service.updateProjectPartial(
        projectId: p.id!, status: ProjectStatus.inProgress);
    var current = service.getProject(p.id!)!;
    expect(current.actualStartDate, isNotNull);
    expect(current.actualEndDate, isNull);

    await service.updateProjectPartial(
        projectId: p.id!, status: ProjectStatus.completed);
    current = service.getProject(p.id!)!;
    expect(current.actualEndDate, isNotNull);
    expect(current.statusHistory!.map((h) => h.status), [
      ProjectStatus.draft,
      ProjectStatus.inProgress,
      ProjectStatus.completed,
    ]);
    expect(current.completionPercentage, 100);

    // L'historique survit au rechargement depuis le disque
    await _reopenHive();
    final reloaded = await _open();
    expect(reloaded.getProject(p.id!)!.statusHistory!.length, 3);
  });
}
