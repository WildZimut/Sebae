import 'package:flutter/material.dart';
import 'services/project_service.dart';
import 'services/file_storage_service.dart';
import 'services/project_settings_service.dart';
import 'views/project_list.dart';
import 'views/project_form.dart';
import 'views/project_detail.dart';

/// Module Gestion de Projet pour l'application
///
/// Ce module permet de gérer:
/// - La création et l'édition de projets
/// - L'organisation des informations projets (identification, objectif, état des lieux, solution proposée)
/// - La gestion des documents et images
/// - La création automatique de l'arborescence de dossiers
/// - La gestion du planning via diagramme de GANTT
/// - La proposition tarifaire
class ProjectModule {
  /// Nom du module
  static const String name = 'project';

  /// Titre du module
  static const String title = 'Gestion de Projet';

  /// Description du module
  static const String description = 
    'Créer et gérer des projets avec documentation complète, images, diagramme de GANTT et proposition tarifaire';

  /// Icône du module
  static const IconData icon = Icons.folder;

  /// Couleur du module
  static const Color color = Colors.deepPurple;

  /// Chemin de la route principale
  static const String route = '/project';

  /// Chemin du formulaire de projet
  static const String formRoute = '/project/form';

  /// Chemin du détail de projet
  static const String detailRoute = '/project/detail';

  /// Service principal des projets
  static final ProjectService _projectService = ProjectService();

  /// Service de stockage de fichiers
  static final FileStorageService _fileStorageService = FileStorageService();

  /// Initialisation du service (à appeler une seule fois)
  static Future<void> ensureInitialized() async {
    if (!_initialized) {
      await _projectService.init();
      await ProjectSettingsService.init();
      _initialized = true;
    }
  }

  /// Etat d'initialisation
  static bool _initialized = false;

  /// Créer une instance du service de projets
  static ProjectService createProjectService() {
    return _projectService;
  }

  /// Créer une instance du service de stockage de fichiers
  static FileStorageService createFileStorageService() {
    return _fileStorageService;
  }

  /// Obtenir la route principale
  static Widget get home => const ProjectList();

  /// Obtenir les routes du module
  static Map<String, WidgetBuilder> get routes => {
    route: (context) => const ProjectList(),
    formRoute: (context) => const ProjectForm(),
    detailRoute: (context) => ProjectDetail(
      projectId: ModalRoute.of(context)!.settings.arguments as String,
    ),
  };

  /// Obtenir le widget de menu pour ce module
  static Widget buildMenuItem(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(title),
      subtitle: Text(description),
      onTap: () {
        Navigator.pushNamed(context, route);
      },
    );
  }

  /// Navigue vers la liste des projets
  static void goToProjectList(BuildContext context) {
    Navigator.pushNamed(context, route);
  }

  /// Navigue vers le formulaire de création de projet
  static void goToProjectForm(BuildContext context) {
    Navigator.pushNamed(context, formRoute);
  }

  /// Navigue vers le détail d'un projet
  static void goToProjectDetail(BuildContext context, String projectId) {
    Navigator.pushNamed(
      context,
      detailRoute,
      arguments: projectId,
    );
  }
}
