import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import '../models/project.dart';
import '../models/project_image.dart';
import '../models/project_document.dart';
import 'project_settings_service.dart';

/// Service pour gérer le stockage de fichiers et la création de dossiers
///
/// Ce service permet de:
/// - Créer l'architecture de dossiers standard pour un projet
/// - Sauvegarder et charger les images et documents localement
/// - Ouvrir les dossiers dans l'explorateur de fichiers
/// - Gérer les chemins des fichiers
class FileStorageService {
  /// Architecture standard des dossiers pour un projet
  /// Basé sur la capture d'écran fournie par l'utilisateur
  static const List<String> standardFolders = [
    '01 - Consultation client',
    '02 - Visites site',
    '03 - Éléments fournisseurs & sous-traitants',
    '04 - Plans & Notices',
    '05 - Calcul Coûts',
    '06 - Dossiers Techniques & Quotation',
    '07 - Cdes & Ordres d\'Achats',
    '08 - Livraison - Réception - MES',
    '09 - Contrat',
  ];

  /// Créer l'architecture de dossiers pour un projet
  ///
  /// Structure: [basePath]\YYYY\trigrammeIV\Nom_du_projet
  ///
  /// [project] : Le projet pour lequel créer les dossiers
  /// [basePath] : Chemin de base (optionnel). Si null, utilise le chemin configuré dans ProjectSettingsService
  /// [projectFolderName] : Nom du dossier projet (optionnel). Si null, utilise le nom de l'affaire
  ///
  /// Retourne une Map avec les noms des dossiers et leurs chemins
  Future<Map<String, String>> createProjectFolderStructure({
    required Project project,
    String? basePath,
    String? projectFolderName,
  }) async {
    // Déterminer le nom du dossier projet
    final folderName = projectFolderName ?? _sanitizeFolderName(project.affairName ?? 'Unnamed_Project');
    
    // Si aucun chemin de base n'est fourni, utiliser le chemin configuré
    final settingsService = ProjectSettingsService.instance;
    settingsService.ensureInitialized();
    final selectedBasePath = basePath ?? settingsService.getBaseProjectsPathWithDefault();
    
    if (selectedBasePath.isEmpty) {
      throw Exception('Impossible de déterminer le chemin de base');
    }
    
    // Obtenir l'année en cours
    final currentYear = DateTime.now().year.toString();
    
    // Extraire le trigramme de l'IV (prendre les 3 premiers caractères)
    final iv = project.identification.iv ?? '';
    final trigramme = iv.isNotEmpty ? iv.substring(0, iv.length >= 3 ? 3 : iv.length).toUpperCase() : 'UNK';
    
    // Construire le chemin complet: basePath/YYYY/trigrammeIV/Nom_du_projet
    final yearPath = path.join(selectedBasePath, currentYear);
    final trigrammePath = path.join(yearPath, trigramme);
    final projectPath = path.join(trigrammePath, folderName);
    
    // Créer toute l'arborescence de dossiers
    final projectDir = Directory(projectPath);
    
    if (await projectDir.exists()) {
      debugPrint('Le dossier projet existe déjà: $projectPath');
    } else {
      await projectDir.create(recursive: true);
      debugPrint('Dossier projet créé: $projectPath');
    }
    
    // Créer tous les sous-dossiers
    final folderPaths = <String, String>{};
    
    for (final folder in standardFolders) {
      final sanitizedFolder = _sanitizeFolderName(folder);
      final folderPath = path.join(projectPath, sanitizedFolder);
      final folderDir = Directory(folderPath);
      
      if (await folderDir.exists()) {
        debugPrint('Sous-dossier existant: $folderPath');
      } else {
        await folderDir.create(recursive: true);
        debugPrint('Sous-dossier créé: $folderPath');
      }
      
      // Stocker le chemin avec le nom original (pas sanitized) pour l'affichage
      folderPaths[folder] = folderPath;
    }
    
    // Sauvegarder le chemin du dossier racine
    folderPaths['root'] = projectPath;
    
    debugPrint('Architecture de dossiers créée avec succès pour le projet: ${project.affairName}');
    
    return folderPaths;
  }

  /// Nettoie un nom pour être utilisé comme nom de dossier
  /// Supprime les caractères interdits dans les noms de fichiers Windows
  String _sanitizeFolderName(String name) {
    // Remplacer les caractères interdits par des underscores
    // Caractères interdits: <>:"|?*\\x00-\\x1F
    final sanitized = name.replaceAll(RegExp(r'[<>:"|?*\x00-\x1F]'), '_');
    
    // Remplacer les barres obliques par des underscores
    return sanitized.replaceAll('/', '_').replaceAll('\\', '_');
  }

  /// Ouvre le dossier du projet dans l'explorateur de fichiers
  Future<bool> openProjectFolder(Project project) async {
    // Vérifier si le chemin root existe
    if (project.folderPaths?.containsKey('root') ?? false) {
      final rootPath = project.folderPaths?['root'] ?? '';
      if (rootPath.isNotEmpty && await Directory(rootPath).exists()) {
        return await _openDirectory(rootPath);
      }
    }
    
    // Sinon, reconstruire le chemin depuis le chemin de base actuel. Le dossier
    // d'un projet porte l'année de sa création (pas l'année en cours) : après
    // un changement de chemin de base, les anciens projets restent retrouvables.
    final settingsService = ProjectSettingsService.instance;
    settingsService.ensureInitialized();
    final basePath = settingsService.getBaseProjectsPathWithDefault();

    final iv = project.identification.iv ?? '';
    final trigramme = iv.isNotEmpty ? iv.substring(0, iv.length >= 3 ? 3 : iv.length).toUpperCase() : 'UNK';
    final folderName = _sanitizeFolderName(project.affairName ?? 'Unnamed_Project');
    final years = <int>{
      if (project.createdDate != null) project.createdDate!.year,
      DateTime.now().year,
    };
    for (final year in years) {
      final projectPath = path.join(basePath, '$year', trigramme, folderName);
      if (await Directory(projectPath).exists()) {
        return await _openDirectory(projectPath);
      }
    }

    // Fallback: essayer avec l'ancienne structure Documents/Sebae/Projects
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final oldProjectPath = path.join(docsDir.path, 'Sebae', 'Projects', folderName);
      if (await Directory(oldProjectPath).exists()) {
        return await _openDirectory(oldProjectPath);
      }
    } catch (e) {
      debugPrint('Erreur lors de la vérification du chemin ancien: $e');
    }
    
    return false;
  }

  /// Ouvre un dossier dans l'explorateur de fichiers
  Future<bool> _openDirectory(String directoryPath) async {
    try {
      // Utiliser open_filex pour ouvrir le dossier
      await OpenFilex.open(directoryPath);
      return true;
    } catch (e) {
      debugPrint('Erreur lors de l\'ouverture du dossier: $e');
      return false;
    }
  }

  /// Ouvre un fichier dans l'application par défaut
  Future<bool> openFile(String filePath) async {
    try {
      await OpenFilex.open(filePath);
      return true;
    } catch (e) {
      debugPrint('Erreur lors de l\'ouverture du fichier: $e');
      return false;
    }
  }

  /// Sauvegarde une image dans le dossier du projet
  ///
  /// [project] : Le projet
  /// [image] : L'image à sauvegarder
  /// [subfolder] : Sous-dossier (optionnel). Si null, utilise '06 - Dossiers Techniques & Quotation'
  ///
  /// Retourne le chemin du fichier sauvegardé
  Future<String> saveProjectImage({
    required Project project,
    required ProjectImage image,
    String? subfolder,
  }) async {
    // Déterminer le sous-dossier
    final targetSubfolder = subfolder ?? '06 - Dossiers Techniques & Quotation';
    
    // Obtenir le chemin du sous-dossier
    String folderPath;
    if (project.folderPaths?.containsKey(targetSubfolder) ?? false) {
      folderPath = project.folderPaths?[targetSubfolder] ?? '';
    } else if (project.folderPaths?.containsKey('root') ?? false) {
      // Créer le sous-dossier s'il n'existe pas
      folderPath = path.join(project.folderPaths?['root'] ?? '', targetSubfolder);
      await Directory(folderPath).create(recursive: true);
    } else {
      // Créer dans le dossier par défaut avec la nouvelle structure
      final settingsService = ProjectSettingsService.instance;
      settingsService.ensureInitialized();
      final basePath = settingsService.getBaseProjectsPathWithDefault();
      
      final currentYear = DateTime.now().year.toString();
      final iv = project.identification.iv ?? '';
      final trigramme = iv.isNotEmpty ? iv.substring(0, iv.length >= 3 ? 3 : iv.length).toUpperCase() : 'UNK';
      final folderName = _sanitizeFolderName(project.affairName ?? 'Unnamed_Project');
      
      final projectPath = path.join(basePath, currentYear, trigramme, folderName);
      folderPath = path.join(projectPath, targetSubfolder);
      await Directory(folderPath).create(recursive: true);
    }
    
    // Générer un nom de fichier unique
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final extension = image.fileExtension;
    final fileName = '${_sanitizeFileName(image.name ?? 'image')}_$timestamp.$extension';
    
    // Chemin complet
    final filePath = path.join(folderPath, fileName);
    
    // Convertir l'image en bytes et sauvegarder
    final bytes = image.bytes;
    if (bytes.isNotEmpty) {
      final file = File(filePath);
      await file.writeAsBytes(bytes);
      debugPrint('Image sauvegardée: $filePath');
      
      return filePath;
    }
    
    throw Exception('Impossible de sauvegarder l\'image: données vides');
  }

  /// Sauvegarde un document (copie le fichier vers le dossier du projet)
  ///
  /// [project] : Le projet
  /// [document] : Le document à sauvegarder
  /// [sourcePath] : Chemin source du fichier (si c'est une copie locale)
  /// [subfolder] : Sous-dossier (optionnel)
  ///
  /// Retourne le chemin du fichier sauvegardé
  Future<String> saveProjectDocument({
    required Project project,
    required ProjectDocument document,
    String? sourcePath,
    String? subfolder,
  }) async {
    // Si le document est déjà une URL, on ne fait rien
    if (document.isUrl) {
      return document.path ?? '';
    }
    
    // Déterminer le sous-dossier en fonction de la catégorie
    String? targetSubfolder = subfolder ?? document.subfolder;
    
    // Si aucune catégorie, utiliser un dossier par défaut
    targetSubfolder ??= '06 - Dossiers Techniques & Quotation';
    
    // Obtenir le chemin du sous-dossier
    String folderPath;
    if (project.folderPaths?.containsKey(targetSubfolder) ?? false) {
      folderPath = project.folderPaths?[targetSubfolder] ?? '';
    } else if (project.folderPaths?.containsKey('root') ?? false) {
      folderPath = path.join(project.folderPaths?['root'] ?? '', targetSubfolder);
      await Directory(folderPath).create(recursive: true);
    } else {
      // Créer dans le dossier par défaut avec la nouvelle structure
      final settingsService = ProjectSettingsService.instance;
      settingsService.ensureInitialized();
      final basePath = settingsService.getBaseProjectsPathWithDefault();
      
      final currentYear = DateTime.now().year.toString();
      final iv = project.identification.iv ?? '';
      final trigramme = iv.isNotEmpty ? iv.substring(0, iv.length >= 3 ? 3 : iv.length).toUpperCase() : 'UNK';
      final folderName = _sanitizeFolderName(project.affairName ?? 'Unnamed_Project');
      
      final projectPath = path.join(basePath, currentYear, trigramme, folderName);
      folderPath = path.join(projectPath, targetSubfolder);
      await Directory(folderPath).create(recursive: true);
    }
    
    // Si un chemin source est fourni, copier le fichier
    if (sourcePath != null && await File(sourcePath).exists()) {
      final sourceFile = File(sourcePath);
      final fileName = path.basename(sourcePath);
      final sanitizedFileName = _sanitizeFileName(fileName);
      final destPath = path.join(folderPath, sanitizedFileName);
      
      await sourceFile.copy(destPath);
      debugPrint('Document copié: $destPath');
      return destPath;
    }
    
    // Sinon, créer un fichier vide avec le nom du document
    final fileName = _sanitizeFileName(document.name ?? 'document');
    final destPath = path.join(folderPath, fileName);
    
    // Créer un fichier vide
    final file = File(destPath);
    await file.create();
    debugPrint('Document créé (vide): $destPath');
    
    return destPath;
  }

  /// Nettoie un nom de fichier
  String _sanitizeFileName(String name) {
    return name.replaceAll(RegExp(r'[<>:"|?*\x00-\x1F]'), '_');
  }

  /// Supprime tous les dossiers d'un projet
  Future<bool> deleteProjectFolders(Project project) async {
    if (project.folderPaths?.containsKey('root') ?? false) {
      final rootPath = project.folderPaths?['root'] ?? '';
      if (rootPath.isEmpty) return false;
      
      try {
        final dir = Directory(rootPath);
        if (await dir.exists()) {
          await dir.delete(recursive: true);
          debugPrint('Dossiers du projet supprimés: $rootPath');
          return true;
        }
      } catch (e) {
        debugPrint('Erreur lors de la suppression des dossiers: $e');
        return false;
      }
    }
    
    return false;
  }

  /// Vérifie si l'architecture de dossiers existe pour un projet
  Future<bool> projectFoldersExist(Project project) async {
    if (project.folderPaths?.containsKey('root') ?? false) {
      final rootPath = project.folderPaths?['root'] ?? '';
      if (rootPath.isEmpty) return false;
      return await Directory(rootPath).exists();
    }
    return false;
  }

  /// Obtient le chemin du dossier racine d'un projet
  String? getProjectRootPath(Project project) {
    return project.folderPaths?['root'];
  }

  /// Obtient le chemin d'un sous-dossier spécifique
  String? getSubfolderPath(Project project, String subfolderName) {
    return project.folderPaths?[subfolderName];
  }

  /// Liste tous les fichiers dans un dossier du projet
  Future<List<FileSystemEntity>> listFilesInSubfolder({
    required Project project,
    required String subfolderName,
    bool recursive = false,
  }) async {
    final folderPath = getSubfolderPath(project, subfolderName);
    
    if (folderPath == null) {
      return [];
    }
    
    final dir = Directory(folderPath);
    if (!await dir.exists()) {
      return [];
    }
    
    if (recursive) {
      return await dir.list(recursive: true).toList();
    } else {
      return await dir.list().toList();
    }
  }

  /// Liste toutes les images dans les dossiers d'un projet
  Future<List<File>> listAllImages(Project project) async {
    final allFiles = <File>[];
    
    for (final folderName in standardFolders) {
      final files = await listFilesInSubfolder(project: project, subfolderName: folderName, recursive: true);
      for (final entity in files) {
        if (entity is File) {
          final extension = path.extension(entity.path).toLowerCase();
          if (['.jpg', '.jpeg', '.png', '.gif', '.webp'].contains(extension)) {
            allFiles.add(entity);
          }
        }
      }
    }
    
    return allFiles;
  }

  /// Liste tous les documents dans les dossiers d'un projet
  Future<List<File>> listAllDocuments(Project project) async {
    final allFiles = <File>[];
    
    for (final folderName in standardFolders) {
      final files = await listFilesInSubfolder(project: project, subfolderName: folderName, recursive: true);
      for (final entity in files) {
        if (entity is File) {
          final extension = path.extension(entity.path).toLowerCase();
          if (['.pdf', '.doc', '.docx', '.xls', '.xlsx', '.txt'].contains(extension)) {
            allFiles.add(entity);
          }
        }
      }
    }
    
    return allFiles;
  }

  /// Créer un fichier de documentation pour le projet
  /// Par exemple: README.md, info.txt, etc.
  Future<File> createProjectInfoFile(Project project) async {
    final rootPath = getProjectRootPath(project);
    
    if (rootPath == null) {
      throw Exception('Chemin racine du projet non trouvé');
    }
    
    final infoPath = path.join(rootPath, 'INFO.txt');
    final file = File(infoPath);
    
    final content = '''
Projet: ${project.affairName ?? ''}
Client: ${project.clientName ?? ''}
IV: ${project.ivName ?? ''}
Date de création: ${(project.createdDate?.toIso8601String() ?? '').split('T').first}
Statut: ${project.status?.name ?? ''}
Priorité: ${project.priority?.name ?? ''}

Objectif:
${project.objective ?? ''}

Nom du dossier: ${path.basename(rootPath)}
''';
    
    await file.writeAsString(content);
    return file;
  }

  /// Sélectionne un dossier via une boîte de dialogue (utilise file_picker)
  Future<String?> pickDirectory() async {
    // Utiliser file_picker pour sélectionner un dossier
    // Note: file_picker ne permet pas de sélectionner des dossiers directement sur tous les systèmes
    // Mais on peut essayer
    try {
      // Pour l'instant, on retourne null et on utilise le chemin par défaut
      return null;
    } catch (e) {
      debugPrint('Erreur lors de la sélection du dossier: $e');
      return null;
    }
  }

  @override
  String toString() => 'FileStorageService';
}
