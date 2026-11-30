import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/assessment_template_service.dart';
import '../models/assessment_template.dart';
import 'template_editor.dart';

/// Page de gestion des templates d'assessment
class TemplateManager extends StatefulWidget {
  const TemplateManager({super.key});

  @override
  State<TemplateManager> createState() => _TemplateManagerState();
}

class _TemplateManagerState extends State<TemplateManager> {
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initService();
  }

  Future<void> _initService() async {
    try {
      final service = Provider.of<AssessmentTemplateService>(context, listen: false);
      await service.init();
      setState(() {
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
    final service = Provider.of<AssessmentTemplateService>(context);
    final templates = service.templates;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Gestion des Modèles')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Gestion des Modèles')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error, color: Colors.red, size: 64),
              const SizedBox(height: 16),
              Text('Erreur: $_error'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _initService,
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestion des Modèles d\'Assessment'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _initService,
            tooltip: 'Rafraîchir',
          ),
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: _showCreateTemplateDialog,
            tooltip: 'Nouveau Modèle',
          ),
        ],
      ),
      body: Column(
        children: [
          // En-tête avec info sur le template par défaut
          if (service.defaultTemplateId != null) ...[
            Card(
              margin: const EdgeInsets.all(8.0),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    const Icon(Icons.star, color: Colors.amber),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Template par défaut',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            service.defaultTemplate?.name ?? 'Aucun',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          
          // Statistiques globales
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildStatItem(
                    context,
                    'Total Modèles',
                    '${templates.length}',
                    Icons.assessment,
                  ),
                  _buildStatItem(
                    context,
                    'Total Thèmes',
                    '${_getTotalThemeCount(templates)}',
                    Icons.category,
                  ),
                  _buildStatItem(
                    context,
                    'Total Questions',
                    '${_getTotalQuestionCount(templates)}',
                    Icons.question_answer,
                  ),
                ],
              ),
            ),
          ),
          
          // Liste des templates
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(8.0),
              itemCount: templates.length,
              itemBuilder: (context, index) {
                final template = templates[index];
                return _buildTemplateCard(context, template, service);
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showCreateTemplateDialog,
        tooltip: 'Créer un nouveau modèle',
        child: const Icon(Icons.add),
      ),
    );
  }

  /// Construit un item de statistiques
  Widget _buildStatItem(BuildContext context, String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 32, color: Theme.of(context).primaryColor),
        const SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }

  /// Compte le nombre total de thèmes dans tous les templates
  int _getTotalThemeCount(List<AssessmentTemplate> templates) {
    return templates.fold(0, (sum, t) => sum + t.themeCount);
  }

  /// Compte le nombre total de questions dans tous les templates
  int _getTotalQuestionCount(List<AssessmentTemplate> templates) {
    return templates.fold(0, (sum, t) => sum + t.totalQuestionCount);
  }

  /// Construit une carte pour un template
  Widget _buildTemplateCard(
    BuildContext context,
    AssessmentTemplate template,
    AssessmentTemplateService service
  ) {
    final isDefault = service.defaultTemplateId == template.id;
    
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      elevation: isDefault ? 4 : 2,
      child: ListTile(
        contentPadding: const EdgeInsets.all(16.0),
        leading: isDefault 
            ? const Icon(Icons.star, color: Colors.amber) 
            : const Icon(Icons.assessment_outlined),
        title: Text(
          template.name,
          style: TextStyle(
            fontWeight: isDefault ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(template.description),
            const SizedBox(height: 8),
            Row(
              children: [
                _buildMiniStat('${template.themeCount} thèmes', Icons.category),
                const SizedBox(width: 16),
                _buildMiniStat('${template.totalQuestionCount} questions', Icons.question_answer),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'v${template.version} • ${_formatDate(template.created)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) => _handleTemplateAction(value, template, service),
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
              value: 'edit_structure',
              child: ListTile(
                leading: Icon(Icons.edit_note),
                title: Text('Modifier la structure'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            if (!isDefault) ...[
              const PopupMenuItem<String>(
                value: 'set_default',
                child: ListTile(
                  leading: Icon(Icons.star),
                  title: Text('Définir par défaut'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
            const PopupMenuItem<String>(
              value: 'duplicate',
              child: ListTile(
                leading: Icon(Icons.copy),
                title: Text('Dupliquer'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem<String>(
              value: 'export',
              child: ListTile(
                leading: Icon(Icons.download),
                title: Text('Exporter'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            if (service.templates.length > 1) ...[
              const PopupMenuItem<String>(
                value: 'delete',
                child: ListTile(
                  leading: Icon(Icons.delete, color: Colors.red),
                  title: Text('Supprimer', style: TextStyle(color: Colors.red)),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ],
        ),
        onTap: () {
          // Ouvrir le template pour visualisation
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TemplateEditor(templateId: template.id),
            ),
          );
        },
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

  /// Gère les actions sur un template
  Future<void> _handleTemplateAction(
    String action,
    AssessmentTemplate template,
    AssessmentTemplateService service
  ) async {
    switch (action) {
      case 'edit':
        _showEditTemplateDialog(template);
        break;
      case 'edit_structure':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TemplateEditor(templateId: template.id),
          ),
        );
        break;
      case 'set_default':
        await service.setDefaultTemplate(template.id);
        break;
      case 'duplicate':
        _showDuplicateTemplateDialog(template);
        break;
      case 'export':
        _exportTemplate(template);
        break;
      case 'delete':
        _showDeleteConfirmation(template, service);
        break;
    }
  }

  /// Affiche le dialogue de création de template
  Future<void> _showCreateTemplateDialog() async {
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();
    
    return showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Créer un nouveau modèle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nom du modèle',
                    hintText: 'Ex: Assessment Technique',
                  ),
                  autofocus: true,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: descriptionController,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'Description du modèle...',
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 16),
                CheckboxListTile(
                  title: const Text('Définir comme modèle par défaut'),
                  value: false,
                  onChanged: null,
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
                final service = Provider.of<AssessmentTemplateService>(context, listen: false);
                await service.createTemplate(
                  name: nameController.text,
                  description: descriptionController.text,
                  setAsDefault: false,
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

  /// Affiche le dialogue de modification de template
  Future<void> _showEditTemplateDialog(AssessmentTemplate template) async {
    final nameController = TextEditingController(text: template.name);
    final descriptionController = TextEditingController(text: template.description);
    
    return showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Modifier le modèle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nom du modèle',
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
                final service = Provider.of<AssessmentTemplateService>(context, listen: false);
                await service.updateTemplate(
                  template.id,
                  name: nameController.text,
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

  /// Affiche le dialogue de duplication de template
  Future<void> _showDuplicateTemplateDialog(AssessmentTemplate template) async {
    final nameController = TextEditingController(
      text: '${template.name} (Copie)'
    );
    
    return showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Dupliquer le modèle'),
          content: TextField(
            controller: nameController,
            decoration: const InputDecoration(
              labelText: 'Nom de la copie',
              hintText: 'Ex: Assessment Technique (Copie)',
            ),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () async {
                final service = Provider.of<AssessmentTemplateService>(context, listen: false);
                await service.duplicateTemplate(template.id, nameController.text);
                if (mounted) {
                  Navigator.pop(context);
                }
              },
              child: const Text('Dupliquer'),
            ),
          ],
        );
      },
    );
  }

  /// Affiche la confirmation de suppression
  Future<void> _showDeleteConfirmation(
    AssessmentTemplate template,
    AssessmentTemplateService service
  ) async {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer le modèle'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Vous êtes sur le point de supprimer le modèle:'),
            const SizedBox(height: 8),
            Text(
              template.name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Cette action ne peut pas être annulée. Tous les assessments utilisant ce modèle resteront intacts mais devront être associés à un autre modèle.',
              style: TextStyle(color: Colors.orange),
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
        await service.deleteTemplate(template.id);
      }
    });
  }

  /// Exporte un template
  Future<void> _exportTemplate(AssessmentTemplate template) async {
    final service = Provider.of<AssessmentTemplateService>(context, listen: false);
    final jsonString = service.exportTemplate(template.id);
    
    // Copier dans le presse-papier
    // TODO: Implémenter la copie dans le presse-papier
    
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Template Exporté'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Le template "${template.name}" a été exporté avec succès.'),
              const SizedBox(height: 16),
              const Text('JSON:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SizedBox(
                height: 200,
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: SelectableText(
                    jsonString,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 10),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }
}
