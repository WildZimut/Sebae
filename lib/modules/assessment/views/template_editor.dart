import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/assessment_template_service.dart';
import '../models/assessment_template.dart';
import '../models/theme.dart' as assessment_theme;


/// Éditeur de template d'assessment
/// 
/// Cette page permet de modifier la structure d'un template (thèmes, questions, etc.)
class TemplateEditor extends StatefulWidget {
  final String templateId;

  const TemplateEditor({super.key, required this.templateId});

  @override
  State<TemplateEditor> createState() => _TemplateEditorState();
}

class _TemplateEditorState extends State<TemplateEditor> {
  bool _isLoading = true;
  AssessmentTemplate? _template;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTemplate();
  }

  Future<void> _loadTemplate() async {
    try {
      final service = Provider.of<AssessmentTemplateService>(context, listen: false);
      await service.init();
      
      final template = service.getTemplate(widget.templateId);
      if (template == null) {
        throw Exception('Template non trouvé: ${widget.templateId}');
      }
      
      setState(() {
        _template = template;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Éditeur de Modèle')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Éditeur de Modèle')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error, color: Colors.red, size: 64),
              const SizedBox(height: 16),
              Text('Erreur: $_error'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadTemplate,
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    }

    if (_template == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Éditeur de Modèle')),
        body: const Center(child: Text('Template non trouvé')),
      );
    }

    final service = Provider.of<AssessmentTemplateService>(context);
    final themes = _template!.sortedThemes;

    return Scaffold(
      appBar: AppBar(
        title: Text(_template!.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadTemplate,
            tooltip: 'Rafraîchir',
          ),
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: () {
              // La sauvegarde est automatique via le service
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Modifications sauvegardées automatiquement')),
              );
            },
            tooltip: 'Sauvegarder',
          ),
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () {
              // Retourner à l'éditeur de base pour modifier les métadonnées
              Navigator.of(context).pop();
            },
            tooltip: 'Modifier les informations',
          ),
        ],
      ),
      body: Column(
        children: [
          // En-tête avec informations du template
          Card(
            margin: const EdgeInsets.all(8.0),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _template!.name,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(_template!.description),
                  const SizedBox(height: 8),
                  Text(
                    'Version: ${_template!.version} • Créé le: ${_formatDate(_template!.created)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _buildMiniStat('${themes.length} thèmes', Icons.category),
                      const SizedBox(width: 16),
                      _buildMiniStat('${_template!.totalQuestionCount} questions', Icons.question_answer),
                    ],
                  ),
                ],
              ),
            ),
          ),
          
          // Statistiques par thème
          if (themes.isNotEmpty) ...[
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  children: [
                    const Text(
                      'Thèmes',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Nouveau Thème'),
                      onPressed: _showCreateThemeDialog,
                    ),
                  ],
                ),
              ),
            ),
          ],
          
          // Liste des thèmes
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(8.0),
              itemCount: themes.length,
              itemBuilder: (context, index) {
                final theme = themes[index];
                return _buildThemeCard(context, theme, service);
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showCreateThemeDialog,
        tooltip: 'Ajouter un thème',
        child: const Icon(Icons.add),
      ),
    );
  }

  /// Construit un mini item de statistiques
  Widget _buildMiniStat(String text, IconData icon) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: Colors.grey[600]),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );
  }

  /// Formate une date pour l'affichage
  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  /// Construit une carte pour un thème
  Widget _buildThemeCard(
    BuildContext context,
    assessment_theme.Theme theme,
    AssessmentTemplateService service
  ) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16.0),
        leading: Icon(
          Icons.folder,
          color: Theme.of(context).primaryColor,
        ),
        title: Text(
          theme.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(theme.description),
            const SizedBox(height: 8),
            Text(
              '${theme.questionCount} questions • Ordre: ${theme.order}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) => _handleThemeAction(value, theme, service),
          itemBuilder: (context) => [
            const PopupMenuItem<String>(
              value: 'edit',
              child: ListTile(
                leading: Icon(Icons.edit),
                title: Text('Modifier'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem<String>(
              value: 'questions',
              child: ListTile(
                leading: Icon(Icons.list),
                title: Text('Voir les questions'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem<String>(
              value: 'reorder',
              child: ListTile(
                leading: Icon(Icons.sort),
                title: Text('Réorganiser'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem<String>(
              value: 'delete',
              child: ListTile(
                leading: Icon(Icons.delete, color: Colors.red),
                title: Text('Supprimer', style: TextStyle(color: Colors.red)),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
        onTap: () {
          // Ouvrir l'éditeur de thème
          // TODO: Implémenter un éditeur de thème dédié
        },
      ),
    );
  }

  /// Gère les actions sur un thème
  Future<void> _handleThemeAction(
    String action,
    assessment_theme.Theme theme,
    AssessmentTemplateService service
  ) async {
    switch (action) {
      case 'edit':
        _showEditThemeDialog(theme);
        break;
      case 'questions':
        // TODO: Ouvrir l'éditeur de questions pour ce thème
        // Il faudra adapter AssessmentEditor pour accepter templateId
        break;
      case 'reorder':
        // TODO: Implémenter la réorganisation des thèmes
        break;
      case 'delete':
        _showDeleteThemeConfirmation(theme, service);
        break;
    }
  }

  /// Affiche le dialogue de création de thème
  Future<void> _showCreateThemeDialog() async {
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();
    
    return showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Créer un nouveau thème'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Titre du thème',
                    hintText: 'Ex: Connaissance Technique',
                  ),
                  autofocus: true,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: descriptionController,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'Description du thème...',
                  ),
                  maxLines: 3,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Le titre est obligatoire')),
                  );
                  return;
                }
                
                final service = Provider.of<AssessmentTemplateService>(context, listen: false);
                await service.addTheme(
                  templateId: widget.templateId,
                  title: nameController.text,
                  description: descriptionController.text,
                );
                if (mounted) {
                  Navigator.pop(context);
                }
              },
              child: const Text('Créer'),
            ),
          ],
        );
      },
    );
  }

  /// Affiche le dialogue de modification de thème
  Future<void> _showEditThemeDialog(assessment_theme.Theme theme) async {
    final nameController = TextEditingController(text: theme.title);
    final descriptionController = TextEditingController(text: theme.description);
    
    return showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Modifier le thème'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Titre du thème',
                  ),
                  autofocus: true,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: descriptionController,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                  ),
                  maxLines: 3,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Le titre est obligatoire')),
                  );
                  return;
                }
                
                final service = Provider.of<AssessmentTemplateService>(context, listen: false);
                await service.updateTheme(
                  templateId: widget.templateId,
                  themeId: theme.id,
                  title: nameController.text,
                  description: descriptionController.text,
                );
                if (mounted) {
                  Navigator.pop(context);
                }
              },
              child: const Text('Sauvegarder'),
            ),
          ],
        );
      },
    );
  }

  /// Affiche la confirmation de suppression de thème
  Future<void> _showDeleteThemeConfirmation(
    assessment_theme.Theme theme,
    AssessmentTemplateService service
  ) async {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer le thème'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Vous êtes sur le point de supprimer le thème:'),
            const SizedBox(height: 8),
            Text(
              theme.title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Toutes les questions de ce thème seront également supprimées.',
              style: const TextStyle(color: Colors.orange),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    ).then((confirmed) async {
      if (confirmed == true) {
        await service.deleteTheme(
          templateId: widget.templateId,
          themeId: theme.id,
        );
      }
    });
  }
}
