import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;

import '../../shared/models/client.dart';
import '../../shared/models/client_group.dart';
import '../../shared/models/client_type.dart';
import '../../shared/models/contact.dart';
import '../../shared/models/iv.dart';
import '../../shared/models/product_range.dart';
import '../../modules/ssdm/models/action_step.dart';
import '../../modules/ssdm/models/action_update.dart';
import '../../modules/ssdm/models/sales_action.dart';
import '../../modules/ssdm/models/sales_plan_entry.dart';
import '../../modules/ssdm/models/ssdm_year.dart';
import '../../modules/ssdm/models/visit.dart';
import '../../modules/ssdm/models/visit_frame.dart';
import '../../modules/technical_products/models/product_family.dart';
import '../../modules/technical_products/models/technical_product.dart';
import '../../modules/technical_products/models/validation_status.dart';
import '../../modules/wuect/models/aide.dart';
import '../../modules/wuect/models/pompe.dart';
import '../../modules/wuect/models/projet.dart';
import '../../modules/wuect/models/systeme.dart';
import '../../modules/project/services/project_adapters.dart';
import '../../modules/project/models/project.dart';
import 'box_names.dart';

/// Initialisation de Hive et ouverture de toutes les boxes.
///
/// Les boxes partagées (`shared_*`) sont ouvertes ici une seule fois :
/// tous les modules y accedent via `Hive.box(...)`.
///
class HiveService {
  static var _initialized = false;
  
  /// Liste des boxes qui n'ont pas pu être ouvertes
  static List<String> _failedBoxes = [];
  
  /// Dernière erreur d'initialisation
  static Exception? _lastInitError;
  
  // ============================================
  // Setters publics pour la récupération
  // ============================================
  
  /// Réinitialise l'état d'initialisation (pour la récupération)
  static set initialized(bool value) => _initialized = value;
  
  /// Réinitialise la liste des boxes en échec (pour la récupération)
  static set failedBoxes(List<String> value) => _failedBoxes = value;

  static void _registerAdapterIfNeeded<T>(TypeAdapter<T> adapter) {
    if (!Hive.isAdapterRegistered(adapter.typeId)) {
      Hive.registerAdapter<T>(adapter);
    }
  }

  static Future<void> _closeAllOpenBoxes() async {
    for (final boxName in BoxNames.all) {
      if (Hive.isBoxOpen(boxName)) {
        await Hive.box(boxName).close();
      }
    }
  }

  /// Nettoie les fichiers .lock Hive laissés par un arrêt abrupt ou un crash.
  /// Ce n'est pas une suppression des bases, seulement des verrouillages stales.
  /// 
  /// [forceRemoveAll] : Si vrai, supprime TOUS les fichiers .lock même récents.
  /// À utiliser quand on est sûr qu'aucune autre instance n'est en cours d'exécution.
  static Future<void> clearStaleHiveLocks(String hivePath, {bool forceRemoveAll = false}) async {
    final hiveDir = Directory(hivePath);
    if (!await hiveDir.exists()) {
      return;
    }

    final entries = await hiveDir.list().toList();
    for (final entry in entries) {
      if (entry is! File) continue;

      final extension = path.extension(entry.path).toLowerCase();
      if (extension != '.lock') continue;

      try {
        if (forceRemoveAll) {
          // Mode agressif : supprimer tous les locks
          await entry.delete();
          debugPrint('Removed Hive lock (forced): ${entry.path}');
        } else {
          // Mode prudent : ne supprimer que les locks anciens (> 5 min)
          final stat = await entry.stat();
          final ageMinutes = DateTime.now().difference(stat.modified).inMinutes;
          if (ageMinutes >= 5) {
            await entry.delete();
            debugPrint('Removed stale Hive lock: ${entry.path}');
          }
        }
      } catch (_) {
        // Ignorer les fichiers encore verrouillés par une instance active.
        debugPrint('Could not remove lock file: ${entry.path} (may be in use)');
      }
    }
  }
  
  /// Méthode de récupération agressive pour débloquer Hive sans effacer les données.
  /// 
  /// Cette méthode doit être appelée quand l'application semble bloquée à cause de Hive.
  /// Elle va :
  /// 1. Fermer toutes les boxes ouvertes
  /// 2. Supprimer TOUS les fichiers .lock (même récents)
  /// 3. Réinitialiser l'état d'initialisation
  /// 4. Permettre à l'application de redémarrer proprement
  /// 
  /// ⚠️ À utiliser uniquement si vous êtes sûr qu'aucune autre instance n'est en cours d'exécution.
  static Future<void> forceUnlockHive() async {
    try {
      debugPrint('HiveService: Starting force unlock procedure...');
      
      // 1. Fermer toutes les boxes ouvertes
      debugPrint('HiveService: Closing all open boxes...');
      await _closeAllOpenBoxes();
      
      // 2. Obtenir le chemin Hive
      final hivePath = await hiveDataPath;
      debugPrint('HiveService: Hive path: $hivePath');
      
      // 3. Supprimer TOUS les fichiers .lock (même récents)
      debugPrint('HiveService: Removing ALL lock files...');
      await clearStaleHiveLocks(hivePath, forceRemoveAll: true);
      
      // 4. Réinitialiser l'état d'initialisation
      debugPrint('HiveService: Resetting initialization state...');
      _initialized = false;
      
      debugPrint('HiveService: Force unlock completed successfully!');
    } catch (e) {
      debugPrint('HiveService: Force unlock failed: $e');
      rethrow;
    }
  }

  static Future<void> init() async {
    if (_initialized) return;

    // Utiliser un répertoire local hors OneDrive pour éviter les problèmes de lock
    final appDir = await getApplicationSupportDirectory();
    final hivePath = path.join(appDir.path, 'hive_data');

    try {
      await Hive.initFlutter(hivePath);
      await clearStaleHiveLocks(hivePath);
    } catch (error) {
      debugPrint('HiveService: Initial init failed: $error');
      if (error is PathAccessException) {
        // Problème d'accès, essayer de nettoyer et réessayer
        await clearStaleHiveLocks(hivePath);
        await Hive.initFlutter(hivePath);
      } else {
        // Problème inconnu, essayer de forcer le déblocage
        debugPrint('HiveService: Trying force unlock...');
        await forceUnlockHive();
        // Réessayer l'initialisation
        await Hive.initFlutter(hivePath);
        await clearStaleHiveLocks(hivePath, forceRemoveAll: true);
      }
    }

    debugPrint('Hive path: ${path.join(appDir.path, "hive_data")}');

    // --- Adapters : entites partagées ---
    _registerAdapterIfNeeded(IvAdapter());
    _registerAdapterIfNeeded(ClientGroupAdapter());
    _registerAdapterIfNeeded(ClientTypeAdapter());
    // Nouveaux modèles partagés
    _registerAdapterIfNeeded(ClientAdapter());
    _registerAdapterIfNeeded(ContactAdapter());
    _registerAdapterIfNeeded(ProductRangeAdapter());

    // --- Adapters : module SSDM ---
    _registerAdapterIfNeeded(SsdmYearAdapter());
    _registerAdapterIfNeeded(SalesPlanEntryAdapter());
    _registerAdapterIfNeeded(SalesActionAdapter());
    _registerAdapterIfNeeded(ActionUpdateAdapter());
    _registerAdapterIfNeeded(ActionStepAdapter());
    // Nouveau modèle SSDM
    _registerAdapterIfNeeded(VisitAdapter());
    // Modèle Trames de Visite
    _registerAdapterIfNeeded(VisitFrameAdapter());
    // --- Adapters : module WUECT ---
    _registerAdapterIfNeeded(AideAdapter());
    _registerAdapterIfNeeded(ProjetAdapter());
    _registerAdapterIfNeeded(SystemeAdapter());
    _registerAdapterIfNeeded(PompeAdapter());
    _registerAdapterIfNeeded(TechnicalProductAdapter());
    _registerAdapterIfNeeded(ProductFamilyAdapter());
    _registerAdapterIfNeeded(ValidationStatusAdapter());
    _registerAdapterIfNeeded(ConfidenceLevelAdapter());
    
    // --- Adapters : module Projet ---
    registerProjectAdapters();

    // --- Ouverture des boxes ---
    // Ouvrir les boxes une par une pour identifier les erreurs
    // IMPORTANT : chaque box doit être ouverte avec son type exact. Hive lève
    // « already open and of type Box<dynamic> » si un service appelle ensuite
    // Hive.box<Project>(...) sur une box ouverte sans type.
    final boxOpeners = <String, Future<void> Function()>{
      BoxNames.migrationFlags: () => Hive.openBox(BoxNames.migrationFlags),
      BoxNames.ivs: () => Hive.openBox<Iv>(BoxNames.ivs),
      BoxNames.clientGroups: () =>
          Hive.openBox<ClientGroup>(BoxNames.clientGroups),
      BoxNames.clientTypes: () =>
          Hive.openBox<ClientType>(BoxNames.clientTypes),
      BoxNames.clients: () => Hive.openBox<Client>(BoxNames.clients),
      BoxNames.contacts: () => Hive.openBox<Contact>(BoxNames.contacts),
      BoxNames.productRanges: () =>
          Hive.openBox<ProductRange>(BoxNames.productRanges),
      BoxNames.ssdmYears: () => Hive.openBox<SsdmYear>(BoxNames.ssdmYears),
      BoxNames.ssdmPlan: () =>
          Hive.openBox<SalesPlanEntry>(BoxNames.ssdmPlan),
      BoxNames.ssdmActions: () =>
          Hive.openBox<SalesAction>(BoxNames.ssdmActions),
      BoxNames.ssdmVisits: () => Hive.openBox<Visit>(BoxNames.ssdmVisits),
      BoxNames.ssdmVisitFrames: () =>
          Hive.openBox<VisitFrame>(BoxNames.ssdmVisitFrames),
      BoxNames.wuectProjets: () => Hive.openBox<Projet>(BoxNames.wuectProjets),
      BoxNames.wuectSystemes: () =>
          Hive.openBox<Systeme>(BoxNames.wuectSystemes),
      BoxNames.wuectPompes: () => Hive.openBox<Pompe>(BoxNames.wuectPompes),
      BoxNames.wuectSettings: () => Hive.openBox(BoxNames.wuectSettings),
      BoxNames.wuectEasyStudies: () =>
          Hive.openBox(BoxNames.wuectEasyStudies),
      BoxNames.technicalProducts: () =>
          Hive.openBox<TechnicalProduct>(BoxNames.technicalProducts),
      BoxNames.one2OneMeetings: () => Hive.openBox(BoxNames.one2OneMeetings),
      BoxNames.projectProjects: () =>
          Hive.openBox<Project>(BoxNames.projectProjects),
      BoxNames.projectSettings: () => Hive.openBox(BoxNames.projectSettings),
    };

    _failedBoxes = [];
    for (final boxName in boxOpeners.keys) {
      try {
        // Un fichier verrouillé par un autre processus peut faire attendre
        // Hive indéfiniment : au bout de 20 s la box passe en échec et
        // l'appli propose la page de récupération au lieu de ne rien afficher.
        await boxOpeners[boxName]!().timeout(const Duration(seconds: 20));
        debugPrint('✓ Opened box: $boxName');
      } catch (e, stackTrace) {
        debugPrint('❌ Failed to open box $boxName: $e');
        debugPrint('Stack: $stackTrace');
        _failedBoxes.add(boxName);
        // NE PAS bloquer le démarrage pour une box
        // On continue pour essayer d'ouvrir les autres
      }
    }
    
    if (_failedBoxes.isNotEmpty) {
      debugPrint('⚠️ Failed to open ${_failedBoxes.length} boxes: $_failedBoxes');
    }

    _initialized = true;
  }

  /// Chemin du dossier des données Hive
  static Future<String> get hiveDataPath async {
    final appDir = await getApplicationSupportDirectory();
    return path.join(appDir.path, 'hive_data');
  }

  /// Exécute une sauvegarde automatique locale à chaque lancement.
  /// L'échec ne bloque pas le démarrage pour ne pas empêcher l'utilisateur.
  static Future<void> autoBackupOnLaunch() async {
    try {
      final backupRoot = Directory(defaultBackupPath);
      if (!await backupRoot.exists()) {
        await backupRoot.create(recursive: true);
      }

      final backupDir = await backupTo(defaultBackupPath);
      debugPrint('Automatic Hive backup created: $backupDir');
    } catch (error) {
      debugPrint('Automatic Hive backup failed: $error');
    }
  }

  /// Sauvegarde les bases de données Hive vers un dossier de backup
  /// Format du dossier: AAAA-MM-DD-HH-MM
  static Future<String> backupTo(String backupRootPath) async {
    final sourcePath = await hiveDataPath;
    final sourceDir = Directory(sourcePath);

    if (!await sourceDir.exists()) {
      throw Exception('Dossier source Hive introuvable: ${sourceDir.path}');
    }

    // Créer le nom du dossier avec timestamp
    final now = DateTime.now();
    final timestamp =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}-'
        '${now.hour.toString().padLeft(2, '0')}-'
        '${now.minute.toString().padLeft(2, '0')}';

    final backupDir = Directory(path.join(backupRootPath, timestamp));
    await backupDir.create(recursive: true);

    // Copier tous les fichiers .hive et .lock
    final files = await sourceDir.list().toList();

    for (final entity in files) {
      if (entity is File) {
        final ext = path.extension(entity.path).toLowerCase();
        // Les .lock ne sont pas copiés pour éviter les conflits de verrouillage sur Windows.
        if (ext == '.hive') {
          final dest = File(
            path.join(backupDir.path, path.basename(entity.path)),
          );
          await entity.copy(dest.path);
        }
      }
    }

    // Nettoyer les anciennes sauvegardes (garder 30 jours)
    final cutoffDate = now.subtract(const Duration(days: 30));
    final backupRoot = Directory(backupRootPath);

    if (await backupRoot.exists()) {
      final backupDirs = await backupRoot
          .list()
          .where((e) => e is Directory)
          .cast<Directory>()
          .toList();

      for (final dir in backupDirs) {
        final dirName = path.basename(dir.path);
        // Vérifier que le nom correspond au format AAAA-MM-DD-HH-MM
        if (dirName.length == 16 && dirName.contains('-')) {
          try {
            final parts = dirName.split('-');
            if (parts.length == 5) {
              final dateTime = DateTime(
                int.parse(parts[0]),
                int.parse(parts[1]),
                int.parse(parts[2]),
                int.parse(parts[3]),
                int.parse(parts[4]),
              );
              if (dateTime.isBefore(cutoffDate)) {
                await dir.delete(recursive: true);
              }
            }
          } catch (e) {
            // Ignorer les erreurs de parsing
          }
        }
      }
    }

    return backupDir.path;
  }

  static Future<void> _copyDirectory(
    Directory source,
    Directory destination,
  ) async {
    await destination.create(recursive: true);

    final entities = await source.list().toList();
    for (final entity in entities) {
      final newPath = path.join(destination.path, path.basename(entity.path));
      if (entity is File) {
        await entity.copy(newPath);
      } else if (entity is Directory) {
        await _copyDirectory(entity, Directory(newPath));
      }
    }
  }

  /// Restaure la sauvegarde Hive la plus récente du dossier de backup.
  /// L'opération est explicite et ne détruit les données courantes qu'avec
  /// `overwrite: true`.
  static Future<void> restoreLatestBackup({bool overwrite = false}) async {
    final backupRoot = Directory(defaultBackupPath);
    if (!await backupRoot.exists()) {
      throw Exception('Aucune sauvegarde détectée dans: ${backupRoot.path}');
    }

    final backupDirs = await backupRoot
        .list()
        .where((entity) => entity is Directory)
        .cast<Directory>()
        .toList();

    if (backupDirs.isEmpty) {
      throw Exception('Aucune sauvegarde détectée dans: ${backupRoot.path}');
    }

    backupDirs.sort((a, b) => b.path.compareTo(a.path));
    await restoreFromBackup(backupDirs.first.path, overwrite: overwrite);
  }

  /// Restaure une sauvegarde Hive sans détruire les données actuelles par défaut.
  ///
  /// `overwrite` doit être mis à `true` pour remplacer l'état actuel.
  /// Cette opération est explicite et sûre : elle ne fait rien sans demande
  /// utilisateur / code spécifique.
  static Future<void> restoreFromBackup(
    String backupDirPath, {
    bool overwrite = false,
  }) async {
    final backupDir = Directory(backupDirPath);
    if (!await backupDir.exists()) {
      throw Exception('Sauvegarde Hive introuvable: ${backupDir.path}');
    }

    final targetPath = await hiveDataPath;
    final targetDir = Directory(targetPath);

    if (await targetDir.exists() && !overwrite) {
      throw Exception(
        'Les données de production existent déjà. Réglez overwrite=true pour restaurer une sauvegarde.',
      );
    }

    if (await targetDir.exists() && overwrite) {
      await targetDir.delete(recursive: true);
    }

    await _copyDirectory(backupDir, targetDir);

    // Fermer les boxes ouvertes afin de recharger les données restaurées.
    await _closeAllOpenBoxes();

    // On relance ensuite l'initialisation de Hive au prochain démarrage.
    _initialized = false;
  }

  /// Chemin par défaut pour les sauvegardes
  static String get defaultBackupPath {
    return r'C:\Users\72904\Dev\Backup\Sebae\hive';
  }
  
  /// Liste des boxes qui n'ont pas pu être ouvertes (pour diagnostic)
  static List<String> get failedBoxes => List.unmodifiable(_failedBoxes);
  
  /// Dernière erreur d'initialisation (pour diagnostic)
  static Exception? get lastInitError => _lastInitError;
  
  /// Vérifie si une box spécifique a échoué à s'ouvrir
  static bool didBoxFail(String boxName) => _failedBoxes.contains(boxName);
  
  /// Nettoie une box en supprimant les fichiers .lock et en forçant la réouverture
  /// Cette méthode peut aider si une box a des problèmes de verrouillage
  static Future<bool> repairBox(String boxName) async {
    try {
      // Fermer la box si elle est ouverte
      if (Hive.isBoxOpen(boxName)) {
        await Hive.box(boxName).close();
      }
      
      // Obtenir le chemin du fichier de la box
      final hivePath = await hiveDataPath;
      final lockPath = path.join(hivePath, '$boxName.lock');
      
      // Supprimer le fichier .lock
      final lockFile = File(lockPath);
      if (await lockFile.exists()) {
        await lockFile.delete();
        debugPrint('✓ Removed lock file: $lockPath');
      }
      
      // Essayer de réouvrir la box
      await Hive.openBox(boxName);
      debugPrint('✓ Successfully repaired box: $boxName');
      
      // Retirer de la liste des boxes en échec si elle y était
      _failedBoxes.remove(boxName);
      
      return true;
    } catch (e) {
      debugPrint('❌ Failed to repair box $boxName: $e');
      return false;
    }
  }
  
  /// Supprime complètement une box problématique (avec sauvegarde)
  /// ⚠️ Cette méthode supprime la box mais crée une sauvegarde d'abord
  static Future<bool> removeCorruptedBox(String boxName) async {
    try {
      final hivePath = await hiveDataPath;
      final backupPath = await _backupBox(boxName, hivePath);
      
      if (backupPath != null) {
        // Fermer la box si elle est ouverte
        if (Hive.isBoxOpen(boxName)) {
          await Hive.box(boxName).close();
        }
        
        // Supprimer la box
        await Hive.deleteBoxFromDisk(boxName);
        debugPrint('✓ Removed corrupted box: $boxName (backup at: $backupPath)');
        
        // Retirer de la liste des boxes en échec
        _failedBoxes.remove(boxName);
        
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('❌ Failed to remove box $boxName: $e');
      return false;
    }
  }
  
  /// Crée une sauvegarde d'une box avant suppression
  static Future<String?> _backupBox(String boxName, String hivePath) async {
    try {
      final backupDir = Directory(await hiveDataPath);
      final backupRoot = Directory('${backupDir.path}_corrupted_backup');
      
      if (!await backupRoot.exists()) {
        await backupRoot.create(recursive: true);
      }
      
      final boxFile = File(path.join(hivePath, '$boxName.hive'));
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final backupFile = File(path.join(backupRoot.path, '${boxName}_$timestamp.hive'));
      
      if (await boxFile.exists()) {
        await boxFile.copy(backupFile.path);
        return backupFile.path;
      }
      return null;
    } catch (e) {
      debugPrint('❌ Failed to backup box $boxName: $e');
      return null;
    }
  }
}
