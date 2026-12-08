import 'project_pdf.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;
import '../project_module.dart';
import '../services/project_service.dart';
import '../services/file_storage_service.dart';
import '../models/project.dart';
import 'project_form.dart';
import 'gantt_chart_view.dart';

/// Page de détail d'un projet
class ProjectDetail extends StatefulWidget {
  final String projectId;

  const ProjectDetail({super.key, required this.projectId});

  @override
  State<ProjectDetail> createState() => _ProjectDetailState();
}

class _ProjectDetailState extends State<ProjectDetail> {
  /// Service des projets
  late final ProjectService _projectService;

  /// Service de stockage de fichiers
  late final FileStorageService _fileStorageService;

  /// Le projet
  Project? _project;

  /// Onglet sélectionné
  int _selectedTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _projectService = ProjectModule.createProjectService();
    _fileStorageService = ProjectModule.createFileStorageService();
    
    // Charger le projet
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadProject();
    });
  }

  /// Charge le projet
  Future<void> _loadProject() async {
    if (!_projectService.isLoaded) {
      await _projectService.init();
    }
    
    final project = _projectService.getProject(widget.projectId);
    if (project != null) {
      setState(() => _project = project);
    } else {
      // Projet non trouvé, retourner à la liste
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Projet non trouvé'),
          backgroundColor: Colors.red,
        ),
      );
      Navigator.pop(context);
    }
  }

  /// Crée les dossiers du projet
  Future<void> _createProjectFolders() async {
    if (_project == null) return;
    
    try {
      final projectId = _project!.id!;
      await _projectService.createProjectFolders(
        projectId: projectId,
        basePath: null,
      );
      
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dossiers du projet créés avec succès'),
          backgroundColor: Colors.green,
        ),
      );
      
      setState(() {});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// Ouvre le dossier du projet
  Future<void> _openProjectFolder() async {
    if (_project == null) return;
    
    final success = await _fileStorageService.openProjectFolder(_project!);
    
    if (!success && !mounted) return;
    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Impossible d\'ouvrir le dossier du projet. Vérifiez que les dossiers ont été créés.'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  /// Met à jour le statut du projet
  Future<void> _updateProjectStatus(ProjectStatus newStatus) async {
    if (_project == null) return;
    
    final updatedProject = _project!.copyWith(status: newStatus);
    await _projectService.updateProject(updatedProject);
    
    if (!mounted) return;
    setState(() => _project = updatedProject);
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Statut mis à jour: ${ProjectStatusExtension(newStatus).name}')),
    );
  }

  /// Met à jour la priorité du projet
  Future<void> _updateProjectPriority(ProjectPriority newPriority) async {
    if (_project == null) return;
    
    final updatedProject = _project!.copyWith(priority: newPriority);
    await _projectService.updateProject(updatedProject);
    
    if (!mounted) return;
    setState(() => _project = updatedProject);
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Priorité mise à jour: ${ProjectPriorityExtension(newPriority).name}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_project == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Projet non trouvé')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    
    return DefaultTabController(
      length: 5,
      initialIndex: _selectedTabIndex,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_project!.affairName ?? ''),
              Text(_project!.clientName ?? '', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Historique des statuts',
              icon: const Icon(Icons.history),
              onPressed: _showStatusHistory,
            ),
            PopupMenuButton<String>(
              tooltip: 'Exports et actions',
              icon: const Icon(Icons.more_vert),
              onSelected: _onMenuAction,
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'sheet', child: Text('Fiche projet (PDF)')),
                PopupMenuItem(value: 'offer', child: Text('Offre client (PDF)')),
                PopupMenuItem(value: 'csv', child: Text('Chiffrage (CSV)')),
                PopupMenuDivider(),
                PopupMenuItem(value: 'duplicate', child: Text('Dupliquer comme modèle')),
              ],
            ),
            // Statut
            PopupMenuButton<ProjectStatus>(
              tooltip: 'Changer le statut',
              icon: Icon(_getStatusIcon(_project!.status ?? ProjectStatus.draft)),
              onSelected: _updateProjectStatus,
              itemBuilder: (context) => ProjectStatus.values.map((status) {
                return PopupMenuItem(
                  value: status,
                  child: Row(
                    children: [
                      Icon(_getStatusIcon(status), size: 18, color: Color(status.colorValue)),
                      const SizedBox(width: 8),
                      Text(ProjectStatusExtension(status).name),
                    ],
                  ),
                );
              }).toList(),
            ),
            // Priorité
            if (_project!.priority != null) ...[
              const SizedBox(width: 8),
              PopupMenuButton<ProjectPriority>(
                tooltip: 'Changer la priorité',
                icon: Icon(Icons.flag, color: Color(_project!.priority!.colorValue)),
                onSelected: _updateProjectPriority,
                itemBuilder: (context) => ProjectPriority.values.map((priority) {
                return PopupMenuItem(
                  value: priority,
                  child: Row(
                    children: [
                      Container(
                        width: 16,
                        height: 16,
                        color: Color(priority.colorValue),
                      ),
                      const SizedBox(width: 8),
                      Text(ProjectPriorityExtension(priority).name),
                    ],
                  ),
                );
              }).toList(),
              ),
            ],
            // Autres actions
            PopupMenuButton<String>(
              tooltip: 'Actions',
              icon: const Icon(Icons.more_vert),
              onSelected: (value) {
                switch (value) {
                  case 'edit':
                    _navigateToEdit();
                    break;
                  case 'folders':
                    _createProjectFolders();
                    break;
                  case 'open_folder':
                    _openProjectFolder();
                    break;
                  case 'delete':
                    _showDeleteDialog();
                    break;
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'edit', child: ListTile(
                  leading: Icon(Icons.edit),
                  title: Text('Éditer'),
                  contentPadding: EdgeInsets.zero,
                )),
                const PopupMenuItem(value: 'folders', child: ListTile(
                  leading: Icon(Icons.folder),
                  title: Text('Créer les dossiers'),
                  contentPadding: EdgeInsets.zero,
                )),
                PopupMenuItem(value: 'open_folder', child: ListTile(
                  leading: const Icon(Icons.open_in_new),
                  title: const Text('Ouvrir le dossier'),
                  contentPadding: EdgeInsets.zero,
                  enabled: _project!.folderPaths?.containsKey('root') ?? false,
                )),
                const PopupMenuItem(value: 'delete', child: ListTile(
                  leading: Icon(Icons.delete, color: Colors.red),
                  title: Text('Supprimer', style: TextStyle(color: Colors.red)),
                  contentPadding: EdgeInsets.zero,
                )),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            // En-tête du projet
            _buildProjectHeader(),
            
            // TabBar
            TabBar(
              isScrollable: true,
              onTap: (index) => setState(() => _selectedTabIndex = index),
              tabs: [
                const Tab(text: 'Résumé'),
                const Tab(text: 'Objectif'),
                const Tab(text: 'État des lieux'),
                const Tab(text: 'Solution'),
                const Tab(text: 'Planning'),
              ],
            ),
            
            // Contenu
            Expanded(
              child: TabBarView(
                children: [
                  _buildSummaryTab(),
                  _buildObjectiveTab(),
                  _buildSiteSurveyTab(),
                  _buildSolutionTab(),
                  _buildPlanningTab(),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: _navigateToEdit,
          tooltip: 'Éditer le projet',
          child: const Icon(Icons.edit),
        ),
      ),
    );
  }

  /// Construit l'en-tête du projet
  Widget _buildProjectHeader() {
    final project = _project!;
    
    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.grey.shade50,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Titre et statut
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.affairName ?? '',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 12,
                      children: [
                        if (project.status != null) ...[
                          Chip(
                            label: Text(ProjectStatusExtension(project.status!).name),
                            backgroundColor: Color(project.status!.colorValue),
                            labelStyle: const TextStyle(color: Colors.white),
                          ),
                        ],
                        if (project.priority != null) ...[
                          Chip(
                            label: Text(ProjectPriorityExtension(project.priority!).name),
                            backgroundColor: Color(project.priority!.colorValue),
                            labelStyle: const TextStyle(color: Colors.white),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              
              // Complétion
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Complétion',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: 80,
                    height: 80,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CircularProgressIndicator(
                          value: project.completionPercentage / 100,
                          backgroundColor: Colors.grey[200],
                          valueColor: AlwaysStoppedAnimation<Color>(
                            project.completionPercentage >= 75 
                                ? Colors.green 
                                : project.completionPercentage >= 50 
                                    ? Colors.orange 
                                    : Colors.red,
                          ),
                        ),
                        Text(
                          '${project.completionPercentage.toStringAsFixed(0)}%',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          
          const SizedBox(height: 12),
          
          // Informations principales
          Row(
            children: [
              const Icon(Icons.person, size: 16, color: Colors.grey),
              const SizedBox(width: 6),
              Text('IV: ${project.ivName}'),
              const SizedBox(width: 16),
              const Icon(Icons.business, size: 16, color: Colors.grey),
              const SizedBox(width: 6),
              Text('Client: ${project.clientName ?? ''}'),
              const SizedBox(width: 16),
              const Icon(Icons.calendar_today, size: 16, color: Colors.grey),
              const SizedBox(width: 6),
              Text('Créé: ${_formatDate(project.createdDate ?? DateTime.now())}'),
            ],
          ),
          
          if (project.identification.projectNumber != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.check_circle_outline, size: 16, color: Colors.grey),
                const SizedBox(width: 6),
                Text('N°: ${project.identification.projectNumber}'),
              ],
            ),
          ],
          
          // Dossiers
          if (project.folderPaths?.containsKey('root') ?? false) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.folder, size: 16, color: Colors.grey),
                const SizedBox(width: 6),
                const Text('Dossier: '),
                TextButton.icon(
                  onPressed: _openProjectFolder,
                  icon: const Icon(Icons.open_in_new, size: 14),
                  label: Text(
                    path.basename(project.folderPaths?['root'] ?? ''),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 0),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: _createProjectFolders,
              icon: const Icon(Icons.create_new_folder, size: 16),
              label: const Text('Créer les dossiers'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Onglet Résumé
  Widget _buildSummaryTab() {
    final project = _project!;
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Statistiques
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Statistiques du projet',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  
                  // Durée
                  if (project.startDate != null && project.endDate != null) ...[
                    _buildStatRow(
                      icon: Icons.date_range,
                      label: 'Durée prévue',
                      value: '${project.plannedDurationDays} jours',
                    ),
                  ],
                  
                  // Durée réelle
                  if (project.actualStartDate != null && project.actualEndDate != null) ...[
                    _buildStatRow(
                      icon: Icons.calendar_today,
                      label: 'Durée réelle',
                      value: '${project.actualDurationDays} jours',
                    ),
                  ],
                  
                  const Divider(),
                  
                  // Contenu
                  _buildStatRow(
                    icon: Icons.image,
                    label: 'Images',
                    value: '${project.totalImages}',
                  ),
                  _buildStatRow(
                    icon: Icons.insert_drive_file,
                    label: 'Documents',
                    value: '${project.totalDocuments}',
                  ),
                  _buildStatRow(
                    icon: Icons.task,
                    label: 'Tâches GANTT',
                    value: '${project.ganttTasks?.length ?? 0}',
                  ),
                  
                  const Divider(),
                  
                  // SWOT
                  _buildStatRow(
                    icon: Icons.thumb_up,
                    label: 'Forces',
                    value: '${(project.siteSurvey?.strengths ?? []).length}',
                  ),
                  _buildStatRow(
                    icon: Icons.thumb_down,
                    label: 'Faiblesses',
                    value: '${(project.siteSurvey?.weaknesses ?? []).length}',
                  ),
                  _buildStatRow(
                    icon: Icons.trending_up,
                    label: 'Opportunités',
                    value: '${(project.siteSurvey?.opportunities ?? []).length}',
                  ),
                  _buildStatRow(
                    icon: Icons.warning,
                    label: 'Menaces',
                    value: '${(project.siteSurvey?.threats ?? []).length}'
                  ),
                ],
              ),
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Notes
          if (project.notes != null && project.notes!.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Notes',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(project.notes!),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          
          // Tags
          if ((project.tags ?? []).isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Tags',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: (project.tags ?? []).map((tag) => Chip(
                        label: Text(tag),
                      )).toList(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Construit une ligne de statistique
  Widget _buildStatRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey),
          const SizedBox(width: 12),
          Text(label, style: const TextStyle(fontSize: 14)),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  /// Onglet Objectif
  Widget _buildObjectiveTab() {
    final project = _project!;
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if ((project.objective ?? '').isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  project.objective ?? '',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ),
          ] else ...[
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Aucun objectif défini pour ce projet',
                  style: TextStyle(color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Onglet État des lieux
  Widget _buildSiteSurveyTab() {
    final project = _project!;
    final siteSurvey = project.siteSurvey;
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Informations de visite
          if ((siteSurvey?.visitDate != null) ||
              (siteSurvey?.siteName?.isNotEmpty ?? false) ||
              (siteSurvey?.siteAddress?.isNotEmpty ?? false) ||
              (siteSurvey?.contactOnSite?.isNotEmpty ?? false)) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Visite du site',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    
                    if (siteSurvey?.siteName?.isNotEmpty ?? false) ...[
                      _buildInfoRow(Icons.location_on, 'Site', siteSurvey!.siteName!),
                      const SizedBox(height: 4),
                    ],
                    
                    if (siteSurvey?.siteAddress?.isNotEmpty ?? false) ...[
                      _buildInfoRow(Icons.home, 'Adresse', siteSurvey!.siteAddress!),
                      const SizedBox(height: 4),
                    ],
                    
                    if (siteSurvey?.contactOnSite?.isNotEmpty ?? false) ...[
                      _buildInfoRow(Icons.person, 'Contact', siteSurvey!.contactOnSite!),
                      const SizedBox(height: 4),
                    ],
                    
                    if (siteSurvey?.visitDate != null) ...[
                      _buildInfoRow(
                        Icons.calendar_today,
                        'Date de visite',
                        _formatDate(siteSurvey!.visitDate!),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          
          // Description
          if ((siteSurvey?.description ?? '').isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Description',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(siteSurvey?.description ?? ''),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          
          // Analyse SWOT
          if ((siteSurvey?.strengths ?? []).isNotEmpty ||
              (siteSurvey?.weaknesses ?? []).isNotEmpty ||
              (siteSurvey?.opportunities ?? []).isNotEmpty ||
              (siteSurvey?.threats ?? []).isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Analyse SWOT',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    
                    // Forces
                    _buildSwotSection(
                      title: 'Forces',
                      items: siteSurvey?.strengths ?? [],
                      color: Colors.green,
                      icon: Icons.check_circle,
                    ),
                    const SizedBox(height: 12),
                    
                    // Faiblesses
                    _buildSwotSection(
                      title: 'Faiblesses',
                      items: siteSurvey?.weaknesses ?? [],
                      color: Colors.red,
                      icon: Icons.highlight_off,
                    ),
                    const SizedBox(height: 12),
                    
                    // Opportunités
                    _buildSwotSection(
                      title: 'Opportunités',
                      items: siteSurvey?.opportunities ?? [],
                      color: Colors.blue,
                      icon: Icons.trending_up,
                    ),
                    const SizedBox(height: 12),
                    
                    // Menaces
                    _buildSwotSection(
                      title: 'Menaces',
                      items: siteSurvey?.threats ?? [],
                      color: Colors.orange,
                      icon: Icons.warning,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          
          // Images et documents
          if ((siteSurvey?.images ?? []).isNotEmpty || (siteSurvey?.documents ?? []).isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pièces jointes',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    
                    if ((siteSurvey?.images ?? []).isNotEmpty) ...[
                      const Text('Images:', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: (siteSurvey?.images ?? []).map((image) => Chip(
                          label: Text(image.name ?? ''),
                          deleteIcon: const Icon(Icons.open_in_new, size: 16),
                        )).toList(),
                      ),
                      const SizedBox(height: 8),
                    ],
                    
                    if ((siteSurvey?.documents ?? []).isNotEmpty) ...[
                      const Text('Documents:', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: (siteSurvey?.documents ?? []).map((doc) => Chip(
                          label: Text(doc.name ?? ''),
                          deleteIcon: const Icon(Icons.open_in_new, size: 16),
                        )).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ] else ...[
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Aucune pièce jointe pour l\'état des lieux',
                  style: TextStyle(color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Construit une section SWOT
  Widget _buildSwotSection({
    required String title,
    required List<String> items,
    required Color color,
    required IconData icon,
  }) {
    if (items.isEmpty) {
      return Container();
    }
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Text(
              '$title (${items.length})',
              style: TextStyle(fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.only(left: 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: items.map((item) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ', style: TextStyle(color: color)),
                  Expanded(child: Text(item)),
                ],
              ),
            )).toList(),
          ),
        ),
      ],
    );
  }

  /// Construit une ligne d'information
  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey),
        const SizedBox(width: 8),
        Text('$label: ', style: const TextStyle(fontWeight: FontWeight.bold)),
        Text(value),
      ],
    );
  }

  /// Onglet Solution proposée
  Widget _buildSolutionTab() {
    final project = _project!;
    final solution = project.proposedSolution;
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Description
          if ((solution?.description ?? '').isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Description',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(solution?.description ?? ''),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          
          // Avantages
          if ((solution?.benefits ?? []).isNotEmpty) ...[
            _buildSection('Avantages', solution?.benefits ?? [], Colors.green, Icons.thumb_up),
            const SizedBox(height: 16),
          ],
          
          // Caractéristiques techniques
          if ((solution?.technicalFeatures ?? []).isNotEmpty) ...[
            _buildSection(
              'Caractéristiques techniques',
              solution?.technicalFeatures ?? [],
              Colors.blue,
              Icons.build,
            ),
            const SizedBox(height: 16),
          ],
          
          // Justification
          if ((solution?.justification ?? '').isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Justification',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(solution?.justification ?? ''),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          
          // Comparaison
          if ((solution?.comparisonWithCurrent ?? '').isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Comparaison avec la solution actuelle',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(solution?.comparisonWithCurrent ?? ''),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          
          // Fournisseurs
          if ((solution?.suppliers ?? []).isNotEmpty) ...[
            _buildSection('Fournisseurs', solution?.suppliers ?? [], Colors.purple, Icons.business),
            const SizedBox(height: 16),
          ],
          
          // Produits
          if ((solution?.proposedProducts ?? []).isNotEmpty) ...[
            _buildSection('Produits proposés', solution?.proposedProducts ?? [], Colors.orange, Icons.shopping_cart),
            const SizedBox(height: 16),
          ],
          
          // Estimation
          if (solution?.estimatedCost != null || solution?.estimatedDurationDays != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Estimation',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    
                    if (solution?.estimatedCost != null) ...[
                      _buildInfoRow(
                        Icons.euro,
                        'Coût estimé',
                        '${(solution?.estimatedCost ?? 0).toStringAsFixed(2)} €',
                      ),
                      const SizedBox(height: 4),
                    ],
                    
                    if (solution?.estimatedDurationDays != null) ...[
                      _buildInfoRow(
                        Icons.date_range,
                        'Durée estimée',
                        '${solution?.estimatedDurationDays ?? 0} jours',
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          
          // Pièces jointes
          if ((solution?.images ?? []).isNotEmpty || (solution?.documents ?? []).isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pièces jointes',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    
                    if ((solution?.images ?? []).isNotEmpty) ...[
                      const Text('Images:', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: (solution?.images ?? []).map((image) => Chip(
                          label: Text(image.name ?? ''),
                          deleteIcon: const Icon(Icons.open_in_new, size: 16),
                        )).toList(),
                      ),
                      const SizedBox(height: 8),
                    ],
                    
                    if ((solution?.documents ?? []).isNotEmpty) ...[
                      const Text('Documents:', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: (solution?.documents ?? []).map((doc) => Chip(
                          label: Text(doc.name ?? ''),
                          deleteIcon: const Icon(Icons.open_in_new, size: 16),
                        )).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Construit une section générique
  Widget _buildSection(String title, List<String> items, Color color, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.bold, color: color),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: items.map((item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('• ', style: TextStyle(color: color)),
                      Expanded(child: Text(item)),
                    ],
                  ),
                )).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Onglet Planning
  Widget _buildPlanningTab() {
    final project = _project!;
    
    if ((project.ganttTasks ?? []).isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.task_alt, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              const Text(
                'Aucune tâche planifiée',
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
              const SizedBox(height: 8),
              const Text(
                'Ajoutez des tâches pour créer un diagramme de GANTT',
                style: TextStyle(color: Colors.grey),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _navigateToEdit,
                icon: const Icon(Icons.add),
                label: const Text('Ajouter des tâches'),
              ),
            ],
          ),
        ),
      );
    }
    
    return GanttChartView(
      tasks: project.ganttTasks ?? [],
      isReadOnly: true,
    );
  }

  /// Navigue vers l'édition du projet
  void _navigateToEdit() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProjectForm(projectId: _project!.id),
      ),
    ).then((_) => _loadProject());
  }

  /// Affiche le dialogue de suppression. Les fichiers du projet sur le disque
  /// ne sont supprimés que si l'utilisateur le demande.
  Future<void> _onMenuAction(String action) async {
    final p = _project;
    if (p == null) return;
    switch (action) {
      case 'sheet':
        await exportProjectPdf(context, p);
      case 'offer':
        await exportOfferPdf(context, p);
      case 'csv':
        await exportPricingCsv(context, p);
      case 'duplicate':
        final messenger = ScaffoldMessenger.of(context);
        final navigator = Navigator.of(context);
        try {
          final copy = await _projectService.duplicateProject(p.id!);
          messenger.showSnackBar(
            const SnackBar(content: Text('Copie créée (brouillon)')),
          );
          navigator.pushReplacement(
            MaterialPageRoute(builder: (_) => ProjectDetail(projectId: copy.id!)),
          );
        } catch (e) {
          messenger.showSnackBar(SnackBar(content: Text('Duplication impossible : $e')));
        }
    }
  }

  /// Affiche l'historique des statuts et les dates réelles
  void _showStatusHistory() {
    final p = _project;
    if (p == null) return;
    String fmt(DateTime? x) => x == null
        ? '—'
        : '${x.day.toString().padLeft(2, '0')}/${x.month.toString().padLeft(2, '0')}/${x.year}';
    final history = (p.statusHistory ?? const <StatusChange>[]).reversed.toList();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Historique des statuts'),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Début prévu : ${fmt(p.startDate)} · réel : ${fmt(p.actualStartDate)}'),
              Text('Fin prévue : ${fmt(p.endDate)} · réelle : ${fmt(p.actualEndDate)}'),
              const Divider(),
              if (history.isEmpty) const Text('Aucun changement enregistré.'),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final h in history)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.circle, size: 12, color: Color(h.status.colorValue)),
                        title: Text(ProjectStatusExtension(h.status).name),
                        subtitle: Text(fmt(h.date)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fermer')),
        ],
      ),
    );
  }

  Future<void> _showDeleteDialog() async {
    final project = _project;
    if (project == null || project.id == null) return;
    final root = project.folderPaths?['root'];
    var deleteFiles = false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Supprimer le projet'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Supprimer le projet "${project.affairName}" ? '
                'Cette action est irréversible.',
              ),
              if (root != null && root.isNotEmpty) ...[
                const SizedBox(height: 12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: deleteFiles,
                  onChanged: (v) => setDialogState(() => deleteFiles = v ?? false),
                  title: const Text('Supprimer aussi le dossier et ses fichiers'),
                  subtitle: Text(root),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Supprimer', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    final success = await _projectService.deleteProject(
      project.id!,
      deleteFiles: deleteFiles,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(success
            ? (deleteFiles
                ? 'Projet et fichiers supprimés'
                : 'Projet supprimé, fichiers conservés')
            : 'Erreur lors de la suppression du projet'),
        backgroundColor: success ? Colors.green : Colors.red,
      ),
    );
    if (success) Navigator.pop(context);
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
}
