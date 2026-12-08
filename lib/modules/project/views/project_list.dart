import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../project_module.dart';
import '../services/project_service.dart';
import '../models/project.dart';
import '../models/project_analytics.dart';
import 'project_form.dart';
import 'project_detail.dart';
import 'project_dashboard.dart';

/// Page principale du module Gestion de Projet
/// Affiche la liste de tous les projets
class ProjectList extends StatefulWidget {
  const ProjectList({super.key});

  @override
  State<ProjectList> createState() => _ProjectListState();
}

class _ProjectListState extends State<ProjectList> {
  /// Service des projets
  late final ProjectService _projectService;

  /// Texte de recherche
  String _searchText = '';

  /// Filtre de statut sélectionné
  ProjectStatus? _selectedStatus;

  /// Filtre de priorité sélectionné
  ProjectPriority? _selectedPriority;

  /// Tri actuel
  SortOption _sortOption = SortOption.recent;

  @override
  void initState() {
    super.initState();
    _projectService = ProjectModule.createProjectService();
    
    // Initialiser le service si ce n'est pas déjà fait
    if (!_projectService.isLoaded && !_projectService.isLoading) {
      _projectService.init();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(ProjectModule.title),
            const Text(
              'Liste des projets',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.dashboard),
            tooltip: 'Tableau de bord et Kanban',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProjectDashboard()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => _showSearchDialog(context),
          ),
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () => _showFilterDialog(context),
          ),
          IconButton(
            icon: const Icon(Icons.sort),
            onPressed: () => _showSortDialog(context),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _navigateToCreateProject(),
            tooltip: 'Créer un nouveau projet',
          ),
        ],
      ),
      body: Consumer<ProjectService>(
        builder: (context, service, child) {
          if (service.isLoading) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (service.error != null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  Text('Erreur: ${service.error}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => service.init(),
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            );
          }

          final projects = _applyFiltersAndSort(service.projects);

          if (projects.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.folder_open, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text(
                    'Aucun projet trouvé',
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _searchText.isNotEmpty || _selectedStatus != null || _selectedPriority != null
                        ? 'Aucun projet ne correspond aux critères de recherche'
                        : 'Créez votre premier projet',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _navigateToCreateProject,
                    icon: const Icon(Icons.add),
                    label: const Text('Créer un projet'),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              await service.init();
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(8),
              itemCount: projects.length + 1,
              itemBuilder: (context, index) {
                if (index < projects.length) {
                  return _buildProjectCard(context, projects[index]);
                }
                // Dernièr élément: espace
                return const SizedBox(height: 8);
              },
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _navigateToCreateProject,
        tooltip: 'Créer un nouveau projet',
        child: const Icon(Icons.add),
      ),
    );
  }

  /// Applique les filtres et le tri aux projets
  List<Project> _applyFiltersAndSort(List<Project> projects) {
    // Filtrer
    var filtered = projects;
    
    if (_searchText.isNotEmpty) {
      final searchLower = _searchText.toLowerCase();
      filtered = filtered
          .where((p) => 
            (p.affairName?.toLowerCase().contains(searchLower) ?? false) ||
            (p.clientName?.toLowerCase().contains(searchLower) ?? false) ||
            (p.ivName?.toLowerCase().contains(searchLower) ?? false) ||
            (p.identification.projectNumber?.toLowerCase().contains(searchLower) ?? false) ||
            (p.objective?.toLowerCase().contains(searchLower) ?? false)
          )
          .toList();
    }
    
    if (_selectedStatus != null) {
      filtered = filtered.where((p) => p.status == _selectedStatus).toList();
    }
    
    if (_selectedPriority != null) {
      filtered = filtered.where((p) => p.priority == _selectedPriority).toList();
    }
    
    // Trier
    return _applySort(filtered);
  }

  /// Applique le tri aux projets
  List<Project> _applySort(List<Project> projects) {
    // Créer une copie modifiable pour éviter l'erreur "Cannot modify an unmodifiable list"
    final sortedProjects = List<Project>.from(projects);
    
    switch (_sortOption) {
      case SortOption.recent:
        sortedProjects.sort((a, b) => (b.createdDate ?? DateTime(0)).compareTo(a.createdDate ?? DateTime(0)));
        break;
      case SortOption.oldest:
        sortedProjects.sort((a, b) => (a.createdDate ?? DateTime(0)).compareTo(b.createdDate ?? DateTime(0)));
        break;
      case SortOption.nameAsc:
        sortedProjects.sort((a, b) => (a.affairName ?? '').compareTo(b.affairName ?? ''));
        break;
      case SortOption.nameDesc:
        sortedProjects.sort((a, b) => (b.affairName ?? '').compareTo(a.affairName ?? ''));
        break;
      case SortOption.completion:
        sortedProjects.sort((a, b) => b.completionPercentage.compareTo(a.completionPercentage));
        break;
      case SortOption.status:
        sortedProjects.sort((a, b) => (a.status?.index ?? 0).compareTo(b.status?.index ?? 0));
        break;
    }
    
    return sortedProjects;
  }

  /// Construit une carte de projet
  Widget _buildProjectCard(BuildContext context, Project project) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      child: InkWell(
        onTap: () => project.id != null ? _navigateToProjectDetail(project.id!) : null,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // En-tête avec statut et priorité
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Icône de statut
                  if (project.status != null) ...[
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Color(project.status!.colorValue),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _getStatusIcon(project.status!),
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ] else ...[
                    const SizedBox(width: 24),
                  ],
                  const SizedBox(width: 8),
                  // Titre et infos
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          project.affairName ?? 'Sans nom',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (project.identification.projectNumber != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            'N°: ${project.identification.projectNumber}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  // Indicateurs
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Priorité
                      if (project.priority != null) ...[
                        Chip(
                          label: Text(ProjectPriorityExtension(project.priority!).name),
                          backgroundColor: Color(project.priority!.colorValue),
                          labelStyle: const TextStyle(color: Colors.white, fontSize: 10),
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ],
                      if (isProjectOverdue(project)) ...[
                        const SizedBox(height: 4),
                        const Chip(
                          label: Text('En retard'),
                          backgroundColor: Colors.red,
                          labelStyle: TextStyle(color: Colors.white, fontSize: 10),
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ],
                      const SizedBox(height: 4),
                      // Pourcentage de complétion
                      Text(
                        '${project.completionPercentage.toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 10,
                          color: project.completionPercentage >= 75 
                              ? Colors.green 
                              : project.completionPercentage >= 50 
                                  ? Colors.orange 
                                  : Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Informations principales
              Row(
                children: [
                  const Icon(Icons.person, size: 14, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(project.clientName ?? '', style: const TextStyle(fontSize: 12)),
                  const SizedBox(width: 16),
                  const Icon(Icons.work, size: 14, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(project.ivName ?? '', style: const TextStyle(fontSize: 12)),
                ],
              ),
              const SizedBox(height: 4),
              // Objectif (aperçu)
              if ((project.objective ?? '').isNotEmpty) ...[
                Text(
                  project.objective ?? '',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade700,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
              ],
              // Date et stats
              Row(
                children: [
                  const Icon(Icons.date_range, size: 12, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(
                    'Créé: ${_formatDate(project.createdDate ?? DateTime.now())}',
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                  const SizedBox(width: 16),
                  const Icon(Icons.image, size: 12, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(
                    '${project.totalImages} images',
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                  const SizedBox(width: 16),
                  const Icon(Icons.insert_drive_file, size: 12, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(
                    '${project.totalDocuments} docs',
                    style: const TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Formate une date pour l'affichage
  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  /// Obtient l'icône pour un statut
  IconData _getStatusIcon(ProjectStatus status) {
    switch (status) {
      case ProjectStatus.draft:
        return Icons.drafts;
      case ProjectStatus.inProgress:
        return Icons.play_arrow;
      case ProjectStatus.waitingForValidation:
        return Icons.pause;
      case ProjectStatus.validated:
        return Icons.check;
      case ProjectStatus.inImplementation:
        return Icons.build;
      case ProjectStatus.completed:
        return Icons.done;
      case ProjectStatus.cancelled:
        return Icons.cancel;
      case ProjectStatus.archived:
        return Icons.archive;
    }
  }

  /// Navigue vers le formulaire de création de projet
  void _navigateToCreateProject() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ProjectForm()),
    );
  }

  /// Navigue vers le détail d'un projet
  void _navigateToProjectDetail(String projectId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProjectDetail(projectId: projectId),
      ),
    );
  }

  /// Affiche la boîte de dialogue de recherche
  Future<void> _showSearchDialog(BuildContext context) async {
    final controller = TextEditingController(text: _searchText);
    
    await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Rechercher un projet'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Texte de recherche',
              hintText: 'Nom, client, IV, objectif...',
              prefixIcon: Icon(Icons.search),
            ),
            onSubmitted: (value) {
              _searchText = value;
              Navigator.pop(context);
              setState(() {});
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            TextButton(
              onPressed: () {
                _searchText = controller.text;
                Navigator.pop(context);
                setState(() {});
              },
              child: const Text('Rechercher'),
            ),
          ],
        );
      },
    );
  }

  /// Affiche la boîte de dialogue de filtrage
  Future<void> _showFilterDialog(BuildContext context) async {
    return showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Filtrer les projets'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Filtre par statut
                const Text('Statut:', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ProjectStatus.values.map((status) {
                    return FilterChip(
                      label: Text(ProjectStatusExtension(status).name),
                      selected: _selectedStatus == status,
                      onSelected: (selected) {
                        _selectedStatus = selected ? status : null;
                        Navigator.pop(context);
                        setState(() {});
                      },
                      backgroundColor: Color(status.colorValue).withValues(alpha: 0.2),
                      selectedColor: Color(status.colorValue),
                      labelStyle: TextStyle(
                        color: _selectedStatus == status ? Colors.white : Colors.black,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                // Filtre par priorité
                const Text('Priorité:', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ProjectPriority.values.map((priority) {
                    return FilterChip(
                      label: Text(ProjectPriorityExtension(priority).name),
                      selected: _selectedPriority == priority,
                      onSelected: (selected) {
                        _selectedPriority = selected ? priority : null;
                        Navigator.pop(context);
                        setState(() {});
                      },
                      backgroundColor: Color(priority.colorValue).withValues(alpha: 0.2),
                      selectedColor: Color(priority.colorValue),
                      labelStyle: TextStyle(
                        color: _selectedPriority == priority ? Colors.white : Colors.black,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                _selectedStatus = null;
                _selectedPriority = null;
                Navigator.pop(context);
                setState(() {});
              },
              child: const Text('Effacer'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fermer'),
            ),
          ],
        );
      },
    );
  }

  /// Affiche la boîte de dialogue de tri
  Future<void> _showSortDialog(BuildContext context) async {
    return showDialog<SortOption>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Trier les projets par'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: SortOption.values.map((option) {
                return RadioListTile<SortOption>(
                  title: Text(option.label),
                  value: option,
                  groupValue: _sortOption,
                  onChanged: (value) {
                    _sortOption = value!;
                    Navigator.pop(context, value);
                  },
                );
              }).toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, _sortOption),
              child: const Text('Appliquer'),
            ),
          ],
        );
      },
    ).then((value) {
      if (value != null) {
        setState(() {});
      }
    });
  }
}

/// Options de tri
enum SortOption {
  recent('Récents d\'abord'),
  oldest('Les plus anciens d\'abord'),
  nameAsc('Nom (A-Z)'),
  nameDesc('Nom (Z-A)'),
  completion('Complétion (élevée d\'abord)'),
  status('Statut');

  final String label;
  const SortOption(this.label);
}
