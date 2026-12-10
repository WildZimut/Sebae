import 'dart:io';
import 'package:path/path.dart' as path;

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'package:hive/hive.dart';
import 'app.dart';
import 'core/storage/hive_service.dart';
import 'core/storage/box_names.dart';
import 'modules/assessment/assessment_module.dart';
import 'modules/project/project_module.dart';
import 'modules/ssdm/services/ssdm_service.dart';
import 'modules/technical_products/services/technical_product_service.dart';
import 'modules/wuect/services/wuect_legacy_migration.dart';
import 'modules/wuect/services/wuect_migration_writer.dart';
import 'package:provider/provider.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Flag pour indiquer si on est en mode récupération d'urgence
bool _isRecoveryMode = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // ============================================
  // SCRIPT DE RÉCUPÉRATION D'URGENCE POUR HIVE
  // ============================================
  Exception? hiveError;
  String? hivePath;
  final failedBoxes = <String>[];
  String? problematicBox;
  
  try {
    await HiveService.init();
    hivePath = await HiveService.hiveDataPath;
    debugPrint('✅ Hive initialized successfully');
    debugPrint('📁 Hive path: $hivePath');
    
    // Vérifier s'il y a eu des boxes en échec (même après init réussie)
    if (HiveService.failedBoxes.isNotEmpty) {
      debugPrint('⚠️ Some boxes failed to open: ${HiveService.failedBoxes}');
      failedBoxes.addAll(HiveService.failedBoxes);
    }
    
  } catch (e, stackTrace) {
    hiveError = e as Exception?;
    hivePath = await HiveService.hiveDataPath;
    debugPrint('❌ Hive init failed: $e');
    debugPrint('Stack: $stackTrace');
    
    // 🎯 IDENTIFIER LA BOX PROBLÉMATIQUE 🎯
    debugPrint('🔍 Looking for problematic box...');
    try {
      final dir = Directory(hivePath);
      if (await dir.exists()) {
        final files = await dir.list().toList();
        for (final file in files) {
          if (file.path.endsWith('.hive')) {
            final boxName = path.basenameWithoutExtension(file.path);
            debugPrint('📦 Testing box: $boxName');
            
            try {
              // Essayer d'ouvrir la box individuellement
              await Hive.openBox(boxName);
              debugPrint('✅ $boxName opened successfully');
            } catch (e2) {
              debugPrint('❌ $boxName FAILED: $e2');
              failedBoxes.add(boxName);
              problematicBox = boxName;
              debugPrint('💡 Problematic box: $boxName');
            }
          }
        }
      }
    } catch (e3) {
      debugPrint('❌ Error while testing boxes: $e3');
    }
    
    // Activer le mode récupération
    _isRecoveryMode = true;
    debugPrint('🚨 RECOVERY MODE ACTIVATED');
    debugPrint('📋 Failed boxes: $failedBoxes');
    debugPrint('🎯 Problematic box: $problematicBox');
  }

  // Migration des données WUECT standalone (ancien dossier de données)
  // vers les boxes de Sebae. Exécutée une seule fois, non bloquante.
  if (!failedBoxes.contains('wuect_projets') && !_isRecoveryMode) {
    await WuectLegacyMigration.runIfNeeded(
      writeEntities: WuectMigrationWriter.writeEntities,
    );
  }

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

  // ============================================
  // DÉMARRAGE NORMAL OU MODE RÉCUPÉRATION
  // ============================================
  
  if (_isRecoveryMode || failedBoxes.isNotEmpty) {
    // Mode récupération : afficher la page d'erreur Hive
    debugPrint('🚨 Starting in RECOVERY MODE');
    runApp(
      MaterialApp(
        home: HiveRecoveryPage(
          error: hiveError,
          hivePath: hivePath,
          failedBoxes: failedBoxes,
          problematicBox: problematicBox,
        ),
      ),
    );
  } else {
    // Mode normal
    debugPrint('✅ Starting in NORMAL MODE');
    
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
}

/// Page affichée en cas d'erreur Hive au démarrage
class HiveRecoveryPage extends StatelessWidget {
  final Exception? error;
  final String? hivePath;
  final List<String> failedBoxes;
  final String? problematicBox;
  
  const HiveRecoveryPage({
    super.key,
    this.error,
    this.hivePath,
    this.failedBoxes = const [],
    this.problematicBox,
  });
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('⚠️ Erreur de bases de données'),
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Impossible de démarrer normalement',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.red),
            ),
            const SizedBox(height: 16),
            const Text(
              'Une erreur est survenue lors du chargement des bases de données Hive. '
              'Vos données ne sont PAS perdues.',
              style: TextStyle(fontSize: 16),
            ),
            
            // Afficher l'erreur
            if (error != null) ...[
              const SizedBox(height: 24),
              const Text(
                'Erreur:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0F0),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red, width: 1),
                ),
                child: SelectableText(
                  error.toString(),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: Colors.red,
                  ),
                ),
              ),
            ],
            
            // Afficher le chemin Hive
            if (hivePath != null) ...[
              const SizedBox(height: 24),
              const Text(
                'Chemin des bases de données:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              const SizedBox(height: 8),
              SelectableText(
                hivePath ?? 'Non disponible',
                style: const TextStyle(
                  fontSize: 12,
                  fontFamily: 'monospace',
                ),
              ),
            ],
            
            // Afficher les boxes en échec
            if (failedBoxes.isNotEmpty) ...[
              const SizedBox(height: 24),
              const Text(
                'Boxes problématiques:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: failedBoxes.map((boxName) => Chip(
                  label: Text(boxName),
                  backgroundColor: Colors.red[100],
                  labelStyle: const TextStyle(color: Colors.red),
                )).toList(),
              ),
            ],
            
            // Box problématique principale
            if (problematicBox != null) ...[
              const SizedBox(height: 24),
              Text(
                'Box la plus problématique: ${problematicBox!}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.red,
                ),
              ),
            ],
            
            const Divider(height: 32),
            
            // Instructions de récupération
            const Text(
              'Solutions possibles:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 16),
            
            // Bouton 1: Forcer le déblocage Hive
            FilledButton.icon(
              icon: const Icon(Icons.lock_open),
              label: const Text('Forcer le déblocage Hive'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                try {
                  await HiveService.forceUnlockHive();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('✅ Hive débloqué. Redémarrez l\'application.'),
                      backgroundColor: Colors.green,
                    ),
                  );
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('❌ Échec: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
            ),
            const SizedBox(height: 16),
            
            // Bouton 2: Réessayer d'ouvrir toutes les boxes
            FilledButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('Réessayer d\'ouvrir les boxes'),
              onPressed: () async {
                try {
                  // Fermer toutes les boxes via une méthode publique
                  // On va utiliser Hive.close() sur chaque box ouverte
                  for (final boxName in BoxNames.all) {
                    if (Hive.isBoxOpen(boxName)) {
                      await Hive.box(boxName).close();
                    }
                  }
                  // Réinitialiser l'état via les setters publics
                  HiveService.initialized = false;
                  HiveService.failedBoxes = [];
                  
                  // Réessayer d'initialiser
                  await HiveService.init();
                  
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('✅ Réinitialisation réussie. Redémarrez l\'application.'),
                      backgroundColor: Colors.green,
                    ),
                  );
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('❌ Échec: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
            ),
            
            // Bouton 3: Ouvrir le dossier Hive
            if (hivePath != null) ...[
              const SizedBox(height: 16),
              TextButton.icon(
                icon: const Icon(Icons.folder_open),
                label: const Text('Ouvrir le dossier Hive'),
                onPressed: () {
                  // Ouvrir le dossier avec l'explorateur de fichiers
                  // Cela permet à l'utilisateur de voir/supprimer les fichiers manuellement
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Chemin: $hivePath'),
                      duration: const Duration(seconds: 5),
                    ),
                  );
                },
              ),
            ],
            
            // Instructions manuelles
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),
            const Text(
              'Solution manuelle:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            SelectableText(
              '''1. Allez dans le dossier: ${hivePath ?? '<chemin>'}
2. Supprimez TOUS les fichiers .lock
3. Si le problème persiste, supprimez le fichier: ${problematicBox ?? '<box>'}.hive
   (ceci supprimera les données de cette box UNIQUEMENT)
4. Redemarrez l'application

⚠️ Vos autres donnees restent intactes !''',
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
              ),
            ),
            
            // Avertissement final
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),
            const Text(
              'Si vous supprimez une box, ses donnees seront perdues. '
              'Mais vos autres boxes et donnees restent intactes.',
              style: TextStyle(color: Colors.orange, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            
            // Bouton de redémarrage
            const SizedBox(height: 24),
            Center(
              child: FilledButton.icon(
                icon: const Icon(Icons.restart_alt),
                label: const Text('Redémarrer l\'application'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  // On ne peut pas vraiment redémarrer depuis Flutter
                  // Mais on peut conseiller à l'utilisateur de le faire manuellement
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Fermez cette fenêtre et relancez l\'application manuellement'),
                      duration: Duration(seconds: 3),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
