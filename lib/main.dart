import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'app.dart';
import 'core/storage/hive_service.dart';
import 'modules/assessment/assessment_module.dart';
import 'modules/project/project_module.dart';
import 'modules/ssdm/services/ssdm_service.dart';
import 'modules/technical_products/services/technical_product_service.dart';
import 'modules/wuect/services/wuect_legacy_migration.dart';
import 'modules/wuect/services/wuect_migration_writer.dart';
import 'package:provider/provider.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await _startApp();
  } catch (error, stack) {
    // Affiche toujours une fenêtre avec la cause, au lieu d'un échec silencieux.
    debugPrint('Sebae: échec au démarrage: $error\n$stack');
    runApp(_StartupErrorApp(error: error, stack: stack));
  }
}

class _StartupErrorApp extends StatelessWidget {
  const _StartupErrorApp({required this.error, required this.stack});
  final Object error;
  final StackTrace stack;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: SelectableText(
              'Sebae n\'a pas pu démarrer.\n\n$error\n\n$stack',
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _startApp() async {
  debugPrint('Sebae: init Hive...');
  await HiveService.init();
  debugPrint('Sebae: Hive OK');
  await HiveService.autoBackupOnLaunch();

  // Migration des données WUECT standalone (ancien dossier de données)
  // vers les boxes de Sebae. Exécutée une seule fois, non bloquante.
  await WuectLegacyMigration.runIfNeeded(
    writeEntities: WuectMigrationWriter.writeEntities,
  );

  // La fenetre est affichee agrandie par le runner Windows
  // (windows/runner/win32_window.cpp) ; window_manager sert a la piloter.
  await windowManager.ensureInitialized();

  // Initialise les données de locale françaises
  await initializeDateFormatting('fr_FR');

  // Services du module Assessment IV : formulaires et réponses, chargés avant
  // runApp pour que les vues disposent des données dès leur ouverture.
  final assessmentTemplateService = AssessmentModule.createTemplateService();
  final assessmentUserService = AssessmentModule.createAssessmentService(
    assessmentTemplateService,
  );
  await assessmentUserService.init();

  // Services du module Gestion de Projet
  // Initialisés avant runApp pour que les vues disposent des données dès leur ouverture.
  final projectService = ProjectModule.createProjectService();
  await projectService.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SsdmService()),
        ChangeNotifierProvider(create: (_) => TechnicalProductService()),
        ChangeNotifierProvider.value(value: assessmentTemplateService),
        ChangeNotifierProvider.value(value: assessmentUserService),
        ChangeNotifierProvider.value(value: projectService),
      ],
      child: const SebaeApp(),
    ),
  );
}
