import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/project_settings_service.dart';

/// Dialogue de configuration des paramètres du module Projet
class ProjectSettingsDialog {
  /// Affiche le dialogue de configuration des paramètres du projet
  /// 
  /// [context] - Le contexte pour afficher le dialogue
  /// [title] - Le titre du dialogue (par défaut: 'Paramètres du module Projet')
  /// [onSaved] - Callback optionnel appelé après la sauvegarde des paramètres
  static void show(
    BuildContext context, {
    String title = 'Paramètres du module Projet',
    Function? onSaved,
  }) {
    final settings = ProjectSettingsService.instance;
    settings.ensureInitialized();
    
    final basePathController = TextEditingController(
      text: settings.baseProjectsPath ?? '',
    );
    
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Configuration du chemin de base pour les dossiers des projets.',
                  style: TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Structure des dossiers:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text(
                  '[Chemin de base]\\YYYY\\trigrammeIV\\Nom_du_projet',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: Colors.blueGrey,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Exemple: C:\\Users\\...\\OneDrive\\1 - Service\\4 - PROJET - INSTALL\\2024\\ABC\\Mon_Projet',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 16),
                
                // Champ pour le chemin de base
                TextFormField(
                  controller: basePathController,
                  decoration: const InputDecoration(
                    labelText: 'Chemin de base',
                    border: OutlineInputBorder(),
                    hintText: 'Ex: C:\\Users\\...\\OneDrive - Grundfos\\1 - Service\\4 - PROJET - INSTALL',
                  ),
                  maxLines: 2,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return null; // Champ optionnel
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                
                // Boutons pour sélectionner un dossier
                Row(
                  children: [
                    ElevatedButton.icon(
                      icon: const Icon(Icons.folder_open, size: 18),
                      label: const Text('Sélectionner le dossier'),
                      onPressed: () async {
                        try {
                          final result = await FilePicker.getDirectoryPath();
                          if (result != null) {
                            setDialogState(() {
                              basePathController.text = result;
                            });
                          }
                        } catch (e) {
                          // Ignorer les erreurs (par exemple, si le plugin n'est pas disponible)
                          debugPrint('Erreur lors de la sélection du dossier: $e');
                        }
                      },
                    ),
                    const SizedBox(width: 12),
                    TextButton.icon(
                      icon: const Icon(Icons.delete, size: 18),
                      label: const Text('Effacer'),
                      onPressed: () {
                        setDialogState(() {
                          basePathController.text = '';
                        });
                      },
                      style: TextButton.styleFrom(foregroundColor: Colors.red),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),
                
                // Aperçu du chemin complet
                const Text(
                  'Aperçu de la structure:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Builder(
                  builder: (context) {
                    final basePath = basePathController.text;
                    if (basePath.isEmpty) {
                      return const Text(
                        'Non configuré - utilisera le chemin par défaut',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      );
                    }
                    final preview = '$basePath\\2024\\ABC\\Nom_du_projet';
                    return Text(
                      preview,
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                        color: Colors.blue,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () async {
                final newPath = basePathController.text.isEmpty ? null : basePathController.text;
                
                // Sauvegarder le chemin
                await settings.saveBaseProjectsPath(newPath);
                
                if (onSaved != null) {
                  onSaved();
                }
                
                // Vérifier que le contexte est toujours monté
                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }
}
