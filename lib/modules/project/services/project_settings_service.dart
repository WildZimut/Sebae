import 'package:hive/hive.dart';
import 'package:flutter/foundation.dart';
import 'package:sebae/core/storage/box_names.dart';

/// Service de gestion des paramètres spécifiques au module Projet
/// Utilise Hive pour la persistance des paramètres
class ProjectSettingsService {
  static final ProjectSettingsService instance = ProjectSettingsService._init();

  // Nom de la box Hive pour les paramètres du module Projet
  static const String _settingsBoxName = BoxNames.projectSettings;

  // Clés des paramètres
  static const String _keyBaseProjectsPath = 'base_projects_path';

  // Box Hive
  late Box _settingsBox;

  bool _loaded = false;

  // Chemin de base pour les dossiers de projets
  // Par défaut: C:\Users\72904\OneDrive - Grundfos\1 - Service\4 - PROJET - INSTALL
  String? _baseProjectsPath;

  ProjectSettingsService._init();

  /// Initialisation de la box Hive
  static Future<void> init() async {
    if (instance._loaded) return;
    instance.ensureInitialized();
    await instance._loadSettings();
  }

  /// Synchrone : garantit que la box est référencée et que les paramètres sont chargés
  /// La box doit être ouverte au démarrage via HiveService.init()
  void ensureInitialized() {
    if (!_loaded) {
      // La box devrait déjà être ouverte par HiveService.init()
      // Si ce n'est pas le cas, Hive.box() l'ouvrira de manière synchrone
      if (!Hive.isBoxOpen(_settingsBoxName)) {
        debugPrint('Warning: project_settings box not opened by HiveService.init()');
      }
      _settingsBox = Hive.box(_settingsBoxName);
      _loadSettingsSync();
      _loaded = true;
    }
  }

  /// Version synchrone du chargement (Box.get est synchrone en Hive)
  void _loadSettingsSync() {
    _baseProjectsPath = _settingsBox.get(_keyBaseProjectsPath);
  }

  /// Chargement des paramètres depuis Hive
  Future<void> _loadSettings() async {
    _baseProjectsPath = _settingsBox.get(_keyBaseProjectsPath);
  }

  /// Chemin de base pour les dossiers de projets
  String? get baseProjectsPath => _baseProjectsPath;

  /// Définit le chemin de base pour les dossiers de projets
  set baseProjectsPath(String? value) {
    _baseProjectsPath = value;
    if (value != null) {
      _settingsBox.put(_keyBaseProjectsPath, value);
    } else {
      _settingsBox.delete(_keyBaseProjectsPath);
    }
  }

  /// Sauvegarde le chemin de base
  Future<void> saveBaseProjectsPath(String? path) async {
    baseProjectsPath = path;
  }

  /// Obtient le chemin de base avec une valeur par défaut
  String getBaseProjectsPathWithDefault() {
    return _baseProjectsPath ?? 
      'C:\\Users\\72904\\OneDrive - Grundfos\\1 - Service\\4 - PROJET - INSTALL';
  }

  /// Réinitialise les paramètres aux valeurs par défaut
  Future<void> resetToDefaults() async {
    _baseProjectsPath = null;
    await _settingsBox.delete(_keyBaseProjectsPath);
  }

  /// Fermeture de la box
  Future<void> close() async {
    await _settingsBox.close();
  }
}
