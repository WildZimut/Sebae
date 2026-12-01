import 'package:flutter/material.dart';

import '../models/simplified_comparison.dart';
import '../services/wuect_easy_study_service.dart';
import 'wuect_easy_screen.dart';

class WuectEasyListScreen extends StatefulWidget {
  const WuectEasyListScreen({super.key});

  @override
  State<WuectEasyListScreen> createState() => _WuectEasyListScreenState();
}

class _WuectEasyListScreenState extends State<WuectEasyListScreen> {
  List<SimplifiedComparison> _studies = [];

  @override
  void initState() {
    super.initState();
    _loadStudies();
  }

  void _loadStudies() {
    setState(() {
      _studies = WuectEasyStudyService.getAll();
    });
  }

  Future<void> _openEditor([SimplifiedComparison? study]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => WuectEasyScreen(study: study)),
    );
    if (mounted) _loadStudies();
  }

  Future<void> _confirmDelete(SimplifiedComparison study) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer l’étude'),
        content: Text('Voulez-vous supprimer « ${study.projectName} » ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirmed == true && study.id != null) {
      await WuectEasyStudyService.delete(study.id!);
      if (mounted) _loadStudies();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('WUECTeasy - Études')),
      body: _studies.isEmpty
          ? const Center(
              child: Text(
                'Aucune étude enregistrée. Créez une nouvelle étude.',
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _studies.length,
              itemBuilder: (context, index) {
                final study = _studies[index];
                final date = study.updatedAt ?? study.createdAt;
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.bolt_outlined),
                    title: Text(study.projectName),
                    subtitle: Text(
                      '${study.systemName1} / ${study.systemName2}'
                      '${date == null ? '' : '\nModifiée le ${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}'}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Supprimer',
                      onPressed: () => _confirmDelete(study),
                    ),
                    onTap: () => _openEditor(study),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle étude'),
      ),
    );
  }
}
