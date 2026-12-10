import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../core/storage/hive_service.dart';
import '../modules/project/services/project_settings_service.dart';
import '../modules/project/widgets/project_settings_dialog.dart';
import 'dart:async';

/// Paramètres de la plateforme Sebae.
class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Paramètres'),
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Quitter',
            onPressed: () => windowManager.close(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Sebae'),
            subtitle: Text(
              'Plateforme modulaire d\'outils métier - v2.0.0\n'
              'Persistance locale : Hive (bases partagées entre modules).',
            ),
          ),
          FutureBuilder<String>(
            future: HiveService.hiveDataPath,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return ListTile(
                  leading: Icon(Icons.storage),
                  title: Text('Chemin des bases de données'),
                  subtitle: Text('Chargement...'),
                );
              }
              return ListTile(
                leading: Icon(Icons.storage),
                title: Text('Chemin des bases de données'),
                subtitle: Text(snapshot.data ?? 'Non disponible'),
              );
            },
          ),
          ListTile(
            leading: Icon(Icons.backup_outlined),
            title: Text('Sauvegarde automatique'),
            subtitle: Text(HiveService.defaultBackupPath),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: FilledButton.icon(
              icon: const Icon(Icons.restore_rounded),
              label: const Text('Réimporter la dernière sauvegarde'),
              onPressed: () async {
                try {
                  await HiveService.restoreLatestBackup(overwrite: true);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Sauvegarde restaurée. Les données ont été réimportées.',
                      ),
                    ),
                  );
                } catch (error) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Restauration impossible: $error'),
                      backgroundColor: Theme.of(context).colorScheme.error,
                    ),
                  );
                }
              },
            ),
          ),
          const Divider(height: 32),
          // Section de récupération Hive
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Récupération Hive',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Débloquer les bases Hive'),
            subtitle: Text(
              'Si l\'application semble bloquée ou ne démarre pas, utilisez ce bouton pour débloquer Hive.',
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 16),
            child: FilledButton.icon(
              icon: const Icon(Icons.lock_open),
              label: const Text('Débloquer Hive'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                try {
                  // Afficher un dialogue de confirmation
                  final shouldUnlock = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Débloquer Hive'),
                      content: const Text(
                        'Cette action va forcer le déblocage des bases Hive en supprimant les fichiers de verrouillage. '
                        'Aucune donnée ne sera perdue.\n\n'
                        'Êtes-vous sûr qu\'aucune autre instance de l\'application n\'est en cours d\'exécution ?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: const Text('Annuler'),
                        ),
                        ElevatedButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Débloquer'),
                        ),
                      ],
                    ),
                  );
                  
                  if (shouldUnlock == true) {
                    await HiveService.forceUnlockHive();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Hive a été débloqué avec succès !'),
                        backgroundColor: Colors.green,
                      ),
                    );
                    // Attendre un peu puis recharger
                    await Future.delayed(const Duration(seconds: 1));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Redémarrez l\'application pour appliquer les changements'),
                      ),
                    );
                  }
                } catch (error) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Échec du déblocage: $error'),
                      backgroundColor: Theme.of(context).colorScheme.error,
                    ),
                  );
                }
              },
            ),
          ),
          ListTile(
            leading: Icon(Icons.extension_outlined),
            title: Text('Modules disponibles'),
            subtitle: Text('SSDM (Service Sales Dev Management)'),
          ),
          ListTile(
            leading: Icon(Icons.schedule),
            title: Text('Modules à venir'),
            subtitle: Text(
              'WUECT (integration + bases partagées), '
              'Contrat Maintenance, Gestion de Projets.',
            ),
          ),
          const Divider(height: 32),
          // Paramètres du module Projet
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Module Gestion de Projet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          FutureBuilder<String?>(
            future: _getProjectBasePath(),
            builder: (context, snapshot) {
              final basePath = snapshot.data ??
                  ProjectSettingsService.instance
                      .getBaseProjectsPathWithDefault();
              return ListTile(
                leading: Icon(Icons.folder_open),
                title: Text('Chemin des dossiers projets'),
                subtitle: Text(
                  basePath,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  icon: Icon(Icons.settings),
                  tooltip: 'Configurer',
                  onPressed: () {
                    ProjectSettingsDialog.show(
                      context,
                      title: 'Paramètres des dossiers projets',
                      onSaved: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Chemin des dossiers projets mis à jour'),
                          ),
                        );
                      },
                    );
                  },
                ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Structure: [Chemin de base]/YYYY/trigrammeIV/Nom_du_projet',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Obtient le chemin de base configuré pour les projets
  static Future<String?> _getProjectBasePath() async {
    final settings = ProjectSettingsService.instance;
    settings.ensureInitialized();
    return settings.baseProjectsPath;
  }
}
