import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../project_module.dart';
import '../services/project_service.dart';
import '../models/project.dart';
import '../models/project_identification.dart';
import '../models/site_survey.dart';
import '../models/proposed_solution.dart';
import '../models/pricing_proposal.dart';
import '../models/gantt_task.dart';
import 'gantt_chart_view.dart';
import 'gantt_task_dialog.dart';
import 'project_detail.dart';
import 'pricing_items_editor.dart';
import 'suggest_field.dart';
import '../models/project_image.dart';
import '../models/project_document.dart';

/// Formulaire de création/édition de projet
class ProjectForm extends StatefulWidget {
  /// ID du projet à éditer (null pour un nouveau projet)
  final String? projectId;

  const ProjectForm({super.key, this.projectId});

  @override
  State<ProjectForm> createState() => _ProjectFormState();
}

class _ProjectFormState extends State<ProjectForm> with SingleTickerProviderStateMixin {
  /// Service des projets
  late final ProjectService _projectService;

  /// Contrôleur de TabBar
  late TabController _tabController;

  /// Formulaires par onglet
  final _formKeys = {
    0: GlobalKey<FormState>(),
    1: GlobalKey<FormState>(),
    2: GlobalKey<FormState>(),
    3: GlobalKey<FormState>(),
    4: GlobalKey<FormState>(),
  };

  /// Données du projet
  Project? _project;

  /// Identification
  final _ivController = TextEditingController();
  final _clientController = TextEditingController();
  final _affairNameController = TextEditingController();
  final _projectNumberController = TextEditingController();
  final _clientReferenceController = TextEditingController();

  /// Objectif
  final _objectiveController = TextEditingController();

  /// État des lieux
  final _siteSurveyDescriptionController = TextEditingController();
  final _siteSurveySiteNameController = TextEditingController();
  final _siteSurveySiteAddressController = TextEditingController();
  final _siteSurveyContactController = TextEditingController();
  DateTime? _siteSurveyVisitDate;
  final List<String> _siteSurveyStrengths = [];
  final List<String> _siteSurveyWeaknesses = [];
  final List<String> _siteSurveyOpportunities = [];
  final List<String> _siteSurveyThreats = [];

  /// Solution proposée
  final _proposedSolutionDescriptionController = TextEditingController();
  final _proposedSolutionJustificationController = TextEditingController();
  final _proposedSolutionComparisonController = TextEditingController();
  final List<String> _proposedSolutionBenefits = [];
  final List<String> _proposedSolutionFeatures = [];
  final List<String> _proposedSolutionSuppliers = [];
  final List<String> _proposedSolutionProducts = [];
  double? _proposedSolutionCost;
  int? _proposedSolutionDuration;

  /// Proposition tarifaire
  final List<PricingItem> _pricingItems = [];

  /// Pièces jointes de la solution proposée
  final List<ProjectImage> _solutionImages = [];
  final List<ProjectDocument> _solutionDocuments = [];

  /// Pièces jointes de l'état des lieux
  final List<ProjectImage> _siteImages = [];
  final List<ProjectDocument> _siteDocuments = [];

  final _pricingTitleController = TextEditingController();
  final _pricingDescriptionController = TextEditingController();
  final _validityController = TextEditingController();
  final _paymentTermsController = TextEditingController();
  final _generalTermsController = TextEditingController();

  /// Planning (GANTT)
  final List<GanttTask> _ganttTasks = [];

  /// Statut et priorité
  ProjectStatus _selectedStatus = ProjectStatus.draft;
  ProjectPriority _selectedPriority = ProjectPriority.medium;

  /// Dates
  DateTime? _startDate;
  DateTime? _endDate;

  /// Empreinte de l'état initial (détection des modifications non enregistrées)
  String _initialSignature = '';

  /// Empreinte de l'état courant du formulaire
  String _signature() => jsonEncode([
    _ivController.text,
    _clientController.text,
    _affairNameController.text,
    _projectNumberController.text,
    _clientReferenceController.text,
    _objectiveController.text,
    _siteSurveyDescriptionController.text,
    _siteSurveySiteNameController.text,
    _siteSurveySiteAddressController.text,
    _siteSurveyContactController.text,
    _siteSurveyVisitDate?.toIso8601String(),
    _siteSurveyStrengths,
    _siteSurveyWeaknesses,
    _siteSurveyOpportunities,
    _siteSurveyThreats,
    _proposedSolutionDescriptionController.text,
    _proposedSolutionJustificationController.text,
    _proposedSolutionComparisonController.text,
    _proposedSolutionBenefits,
    _proposedSolutionFeatures,
    _proposedSolutionSuppliers,
    _proposedSolutionProducts,
    _proposedSolutionCost,
    _proposedSolutionDuration,
    _pricingTitleController.text,
    _pricingDescriptionController.text,
    _validityController.text,
    _paymentTermsController.text,
    _generalTermsController.text,
    _pricingItems.map((i) => i.toJson()).toList(),
    _solutionImages.map((i) => i.id).toList(),
    _siteImages.map((i) => i.id).toList(),
    _siteDocuments.map((d) => d.id).toList(),
    _solutionDocuments.map((d) => d.id).toList(),
    _selectedStatus.name,
    _selectedPriority.name,
    _startDate?.toIso8601String(),
    _endDate?.toIso8601String(),
    _ganttTasks.map((t) => t.toJson()).toList(),
  ]);

  bool get _hasUnsavedChanges => _signature() != _initialSignature;

  /// Indique si le formulaire est en mode édition
  bool get _isEditing => widget.projectId != null;

  @override
  void initState() {
    super.initState();
    _projectService = ProjectModule.createProjectService();
    _tabController = TabController(length: 5, vsync: this);
    
    // Initialiser le service
    if (!_projectService.isLoaded && !_projectService.isLoading) {
      _projectService.init();
    }
    
    // Charger le projet si on est en mode édition
    if (_isEditing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadProject();
      });
    } else {
      // Initialiser avec un nouveau projet
      _initNewProject();
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _disposeControllers();
    super.dispose();
  }

  /// Libère les contrôleurs
  void _disposeControllers() {
    _ivController.dispose();
    _clientController.dispose();
    _affairNameController.dispose();
    _projectNumberController.dispose();
    _clientReferenceController.dispose();
    _objectiveController.dispose();
    _siteSurveyDescriptionController.dispose();
    _siteSurveySiteNameController.dispose();
    _siteSurveySiteAddressController.dispose();
    _siteSurveyContactController.dispose();
    _proposedSolutionDescriptionController.dispose();
    _proposedSolutionJustificationController.dispose();
    _proposedSolutionComparisonController.dispose();
    _pricingTitleController.dispose();
    _pricingDescriptionController.dispose();
    _validityController.dispose();
    _paymentTermsController.dispose();
    _generalTermsController.dispose();
  }

  /// Initialise avec un nouveau projet
  void _initNewProject() {
    _project = Project.empty(
      iv: '',
      client: '',
      affairName: '',
    );
    _initialSignature = _signature();
  }

  /// Charge un projet existant
  Future<void> _loadProject() async {
    if (widget.projectId == null) return;
    
    final project = _projectService.getProject(widget.projectId!);
    if (project == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Projet non trouvé'),
          backgroundColor: Colors.red,
        ),
      );
      Navigator.pop(context);
      return;
    }
    
    setState(() {
      _project = project;
      
      // Identification
      _ivController.text = project.ivName ?? '';
      _clientController.text = project.clientName ?? '';
      _affairNameController.text = project.affairName ?? '';
      _projectNumberController.text = project.identification.projectNumber ?? '';
      _clientReferenceController.text = project.identification.clientReference ?? '';
      
      // Objectif
      _objectiveController.text = project.objective ?? '';
      
      // État des lieux
      _siteSurveyDescriptionController.text = project.siteSurvey?.description ?? '';
      _siteSurveySiteNameController.text = project.siteSurvey?.siteName ?? '';
      _siteSurveySiteAddressController.text = project.siteSurvey?.siteAddress ?? '';
      _siteSurveyContactController.text = project.siteSurvey?.contactOnSite ?? '';
      _siteSurveyVisitDate = project.siteSurvey?.visitDate;
      _siteSurveyStrengths.addAll(project.siteSurvey?.strengths ?? []);
      _siteSurveyWeaknesses.addAll(project.siteSurvey?.weaknesses ?? []);
      _siteSurveyOpportunities.addAll(project.siteSurvey?.opportunities ?? []);
      _siteSurveyThreats.addAll(project.siteSurvey?.threats ?? []);
      
      // Solution proposée
      _proposedSolutionDescriptionController.text = project.proposedSolution?.description ?? '';
      _proposedSolutionJustificationController.text = project.proposedSolution?.justification ?? '';
      _proposedSolutionComparisonController.text = project.proposedSolution?.comparisonWithCurrent ?? '';
      _proposedSolutionBenefits.addAll(project.proposedSolution?.benefits ?? []);
      _proposedSolutionFeatures.addAll(project.proposedSolution?.technicalFeatures ?? []);
      _proposedSolutionSuppliers.addAll(project.proposedSolution?.suppliers ?? []);
      _proposedSolutionProducts.addAll(project.proposedSolution?.proposedProducts ?? []);
      _proposedSolutionCost = project.proposedSolution?.estimatedCost;
      _proposedSolutionDuration = project.proposedSolution?.estimatedDurationDays;
      
      // Proposition tarifaire
      _pricingTitleController.text = project.pricingProposal?.title ?? '';
      _pricingDescriptionController.text = project.pricingProposal?.description ?? '';
      
      _validityController.text =
          project.pricingProposal?.validityDays?.toString() ?? '';
      _paymentTermsController.text =
          (project.pricingProposal?.paymentTerms ?? const <String>[]).join('\n');
      _generalTermsController.text = project.pricingProposal?.generalTerms ?? '';
      _pricingItems.addAll(project.pricingProposal?.items ?? []);
      _solutionImages.addAll(project.proposedSolution?.images ?? []);
      _siteImages.addAll(project.siteSurvey?.images ?? []);
      _siteDocuments.addAll(project.siteSurvey?.documents ?? []);
      _solutionDocuments.addAll(project.proposedSolution?.documents ?? []);

      // GANTT
      _ganttTasks.addAll(project.ganttTasks ?? []);
      
      // Statut et priorité
      _selectedStatus = project.status ?? ProjectStatus.draft;
      _selectedPriority = project.priority ?? ProjectPriority.low;
      
      // Dates
      _startDate = project.startDate;
      _endDate = project.endDate;
    });
    _initialSignature = _signature();
  }

  /// Crée ou met à jour le projet
  Future<void> _saveProject() async {
    // Valider l'onglet actuel
    if (!_formKeys[_tabController.index]!.currentState!.validate()) {
      return;
    }
    
    // Créer l'identification
    final identification = ProjectIdentification(
      iv: _ivController.text,
      client: _clientController.text,
      affairName: _affairNameController.text,
      projectNumber: _projectNumberController.text.isEmpty ? null : _projectNumberController.text,
      clientReference: _clientReferenceController.text.isEmpty ? null : _clientReferenceController.text,
    );
    
    // Créer l'état des lieux
    final previous = _isEditing ? _project : null;
    final siteSurvey = SiteSurvey(
      images: List<ProjectImage>.from(_siteImages),
      documents: List<ProjectDocument>.from(_siteDocuments),
      description: _siteSurveyDescriptionController.text,
      siteName: _siteSurveySiteNameController.text.isEmpty ? null : _siteSurveySiteNameController.text,
      siteAddress: _siteSurveySiteAddressController.text.isEmpty ? null : _siteSurveySiteAddressController.text,
      contactOnSite: _siteSurveyContactController.text.isEmpty ? null : _siteSurveyContactController.text,
      visitDate: _siteSurveyVisitDate,
      strengths: _siteSurveyStrengths,
      weaknesses: _siteSurveyWeaknesses,
      opportunities: _siteSurveyOpportunities,
      threats: _siteSurveyThreats,
    );
    
    // Créer la solution proposée
    final proposedSolution = ProposedSolution(
      images: List<ProjectImage>.from(_solutionImages),
      documents: List<ProjectDocument>.from(_solutionDocuments),
      description: _proposedSolutionDescriptionController.text,
      benefits: _proposedSolutionBenefits,
      technicalFeatures: _proposedSolutionFeatures,
      suppliers: _proposedSolutionSuppliers,
      proposedProducts: _proposedSolutionProducts,
      estimatedCost: _proposedSolutionCost,
      estimatedDurationDays: _proposedSolutionDuration,
      justification: _proposedSolutionJustificationController.text.isEmpty ? null : _proposedSolutionJustificationController.text,
      comparisonWithCurrent: _proposedSolutionComparisonController.text.isEmpty ? null : _proposedSolutionComparisonController.text,
    );
    
    // Créer la proposition tarifaire
    final pricingProposal = (previous?.pricingProposal ?? const PricingProposal()).copyWith(
      title: _pricingTitleController.text,
      items: List<PricingItem>.from(_pricingItems),
      validityDays: int.tryParse(_validityController.text.trim()),
      paymentTerms: _paymentTermsController.text
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList(),
      generalTerms: _generalTermsController.text.trim().isEmpty
          ? null
          : _generalTermsController.text.trim(),
      description: _pricingDescriptionController.text.isEmpty ? null : _pricingDescriptionController.text,
    );
    
    // Créer le projet
    // En édition, on part du projet existant : dates, dossiers, notes et
    // étiquettes que le formulaire ne montre pas sont conservés.
    final project = (previous ?? _project!).copyWith(
      identification: identification,
      objective: _objectiveController.text,
      siteSurvey: siteSurvey,
      proposedSolution: proposedSolution,
      pricingProposal: pricingProposal,
      ganttTasks: _ganttTasks,
      status: _selectedStatus,
      priority: _selectedPriority,
      startDate: _startDate,
      endDate: _endDate,
    );
    
    try {
      Project savedProject;
      if (_isEditing) {
        savedProject = await _projectService.updateProject(project);
        if (!mounted) return;
      } else {
        savedProject = await _projectService.createProject(
          iv: identification.iv ?? '',
          client: identification.client ?? '',
          affairName: identification.affairName ?? '',
          objective: project.objective ?? '',
          projectNumber: identification.projectNumber,
          clientReference: identification.clientReference,
        );
        
        // Mettre à jour avec toutes les données
        final updatedProject = savedProject.copyWith(
          identification: identification,
          objective: project.objective,
          siteSurvey: siteSurvey,
          proposedSolution: proposedSolution,
          pricingProposal: pricingProposal,
          ganttTasks: _ganttTasks,
          status: _selectedStatus,
          priority: _selectedPriority,
          startDate: _startDate,
          endDate: _endDate,
        );
        await _projectService.updateProject(updatedProject);
        
        // Créer les dossiers du projet
        if (updatedProject.id != null) {
          await _projectService.createProjectFolders(
            projectId: updatedProject.id!,
            basePath: null,
          );
        }
      }
      
      // Les images quittent la base : elles sont écrites dans le dossier du projet
      if (savedProject.id != null) {
        await _projectService.persistImagesToDisk(savedProject.id!);
      }
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Projet ${_isEditing ? 'mis à jour' : 'créé'} avec succès'),
          backgroundColor: Colors.green,
        ),
      );
      
      // Naviguer vers le détail du projet
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => ProjectDetail(projectId: savedProject.id!),
        ),
      );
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

  /// Sélectionne une date
  Future<void> _selectDate({
    required BuildContext context,
    DateTime? initialDate,
    required Function(DateTime) onDateSelected,
    String? helpText,
  }) async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: helpText,
    );
    
    if (pickedDate != null && pickedDate != initialDate) {
      onDateSelected(pickedDate);
      setState(() {});
    }
  }

  /// Demande confirmation avant de quitter avec des modifications non enregistrées
  Future<void> _onPopInvoked(bool didPop, Object? result) async {
    if (didPop) return;
    if (!_hasUnsavedChanges) {
      Navigator.pop(context);
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Modifications non enregistrées'),
        content: const Text('Quitter sans enregistrer ? Les modifications seront perdues.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Continuer l\'édition'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Quitter sans enregistrer'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: _onPopInvoked,
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Éditer le projet' : 'Nouveau projet'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: _saveProject,
            tooltip: 'Enregistrer',
          ),
        ],
      ),
      body: Consumer<ProjectService>(
        builder: (context, service, child) {
          if (service.isLoading && _project == null) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }
          
          return Column(
            children: [
              // TabBar
              TabBar(
                controller: _tabController,
                isScrollable: true,
                tabs: const [
                  Tab(text: 'Identification'),
                  Tab(text: 'Objectif'),
                  Tab(text: 'État des lieux'),
                  Tab(text: 'Solution proposée'),
                  Tab(text: 'Planning'),
                ],
              ),
              
              // Contenu
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildIdentificationTab(),
                    _buildObjectiveTab(),
                    _buildSiteSurveyTab(),
                    _buildProposedSolutionTab(),
                    _buildGanttTab(),
                  ],
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: _saveProject,
                child: Text(_isEditing ? 'Mettre à jour le projet' : 'Créer le projet'),
              ),
            ),
            const SizedBox(width: 16),
            if (_isEditing) ...[
              OutlinedButton(
                onPressed: () => Navigator.maybePop(context),
                child: const Text('Annuler'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Onglet Identification
  Widget _buildIdentificationTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKeys[0],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Identification du projet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            
            SuggestField(
              controller: _ivController,
              label: 'IV (Ingénieur des Ventes) *',
              options: sharedIvNames(),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Veuillez indiquer l\'IV';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            
            SuggestField(
              controller: _clientController,
              label: 'Client *',
              options: sharedClientNames(),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Veuillez indiquer le client';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            
            TextFormField(
              controller: _affairNameController,
              decoration: const InputDecoration(
                labelText: 'Nom de l\'affaire *',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Veuillez indiquer le nom de l\'affaire';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            
            TextFormField(
              controller: _projectNumberController,
              decoration: const InputDecoration(
                labelText: 'Numéro de projet',
                border: OutlineInputBorder(),
                hintText: 'Ex: PROJ-2024-001',
              ),
            ),
            const SizedBox(height: 12),
            
            TextFormField(
              controller: _clientReferenceController,
              decoration: const InputDecoration(
                labelText: 'Référence client',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            
            const Divider(),
            const SizedBox(height: 16),
            
            const Text(
              'Dates',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Date de début prévue'),
                      const SizedBox(height: 4),
                      OutlinedButton(
                        onPressed: () => _selectDate(
                          context: context,
                          initialDate: _startDate,
                          onDateSelected: (date) => _startDate = date,
                          helpText: 'Sélectionnez la date de début',
                        ),
                        child: Text(
                          _startDate != null 
                              ? '${_startDate!.day}/${_startDate!.month}/${_startDate!.year}'
                              : 'Sélectionner une date',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Date de fin prévue'),
                      const SizedBox(height: 4),
                      OutlinedButton(
                        onPressed: () => _selectDate(
                          context: context,
                          initialDate: _endDate,
                          onDateSelected: (date) => _endDate = date,
                          helpText: 'Sélectionnez la date de fin',
                        ),
                        child: Text(
                          _endDate != null 
                              ? '${_endDate!.day}/${_endDate!.month}/${_endDate!.year}'
                              : 'Sélectionner une date',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Statut'),
                      const SizedBox(height: 4),
                      DropdownButtonFormField<ProjectStatus>(
                        initialValue: _selectedStatus,
                        items: ProjectStatus.values.map((status) {
                          return DropdownMenuItem(
                            value: status,
                            child: Text(ProjectStatusExtension(status).name),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _selectedStatus = value);
                          }
                        },
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Priorité'),
                      const SizedBox(height: 4),
                      DropdownButtonFormField<ProjectPriority>(
                        initialValue: _selectedPriority,
                        items: ProjectPriority.values.map((priority) {
                          return DropdownMenuItem(
                            value: priority,
                            child: Text(ProjectPriorityExtension(priority).name),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _selectedPriority = value);
                          }
                        },
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Onglet Objectif
  Widget _buildObjectiveTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKeys[1],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Objectif du projet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Décrivez les objectifs principaux de ce projet',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            
            TextFormField(
              controller: _objectiveController,
              decoration: const InputDecoration(
                labelText: 'Objectif',
                border: OutlineInputBorder(),
                hintText: 'Ex: Moderniser le système de gestion pour améliorer la productivité...',
                alignLabelWithHint: true,
              ),
              maxLines: 8,
              textInputAction: TextInputAction.newline,
              validator: (value) {
                // L'objectif n'est pas obligatoire
                return null;
              },
            ),
            const SizedBox(height: 16),
            
            const Text(
              'Conseils:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...[
              "- Soyez précis et mesurable\n- Indiquez les bénéfices attendus\n- Mentionnez les contraintes éventuelles"
            ].map((text) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('• ', style: TextStyle(color: Colors.orange)),
                  Expanded(child: Text(text, style: const TextStyle(fontSize: 12))),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }

  /// Onglet État des lieux
  Widget _buildSiteSurveyTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKeys[2],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'État des lieux de la solution en place',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Décrivez la situation actuelle, les problèmes rencontrés, etc.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            
            // Visite du site
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Informations de visite',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    
                    TextFormField(
                      controller: _siteSurveySiteNameController,
                      decoration: const InputDecoration(
                        labelText: 'Nom du site',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    
                    TextFormField(
                      controller: _siteSurveySiteAddressController,
                      decoration: const InputDecoration(
                        labelText: 'Adresse du site',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    
                    TextFormField(
                      controller: _siteSurveyContactController,
                      decoration: const InputDecoration(
                        labelText: 'Contact sur place',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    
                    OutlinedButton(
                      onPressed: () => _selectDate(
                        context: context,
                        initialDate: _siteSurveyVisitDate,
                        onDateSelected: (date) => _siteSurveyVisitDate = date,
                        helpText: 'Date de la visite du site',
                      ),
                      child: Text(
                        _siteSurveyVisitDate != null 
                            ? 'Date de visite: ${_siteSurveyVisitDate!.day}/${_siteSurveyVisitDate!.month}/${_siteSurveyVisitDate!.year}'
                            : 'Sélectionner la date de visite',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            
            // Description
            TextFormField(
              controller: _siteSurveyDescriptionController,
              decoration: const InputDecoration(
                labelText: 'Description de l\'état des lieux',
                border: OutlineInputBorder(),
                hintText: 'Décrivez la situation actuelle, les équipements en place, les problèmes identifiés...',
                alignLabelWithHint: true,
              ),
              maxLines: 6,
              textInputAction: TextInputAction.newline,
            ),
            const SizedBox(height: 16),
            
            // Analyse SWOT
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Analyse SWOT',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Identifiez les forces, faiblesses, opportunités et menaces',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    
                    // Forces
                    _buildListSection(
                      title: 'Forces',
                      items: _siteSurveyStrengths,
                      color: Colors.green,
                      icon: Icons.check_circle,
                      onAdd: (text) => setState(() => _siteSurveyStrengths.add(text)),
                      onRemove: (index) => setState(() => _siteSurveyStrengths.removeAt(index)),
                    ),
                    const SizedBox(height: 12),
                    
                    // Faiblesses
                    _buildListSection(
                      title: 'Faiblesses',
                      items: _siteSurveyWeaknesses,
                      color: Colors.red,
                      icon: Icons.highlight_off,
                      onAdd: (text) => setState(() => _siteSurveyWeaknesses.add(text)),
                      onRemove: (index) => setState(() => _siteSurveyWeaknesses.removeAt(index)),
                    ),
                    const SizedBox(height: 12),
                    
                    // Opportunités
                    _buildListSection(
                      title: 'Opportunités',
                      items: _siteSurveyOpportunities,
                      color: Colors.blue,
                      icon: Icons.trending_up,
                      onAdd: (text) => setState(() => _siteSurveyOpportunities.add(text)),
                      onRemove: (index) => setState(() => _siteSurveyOpportunities.removeAt(index)),
                    ),
                    const SizedBox(height: 12),
                    
                    // Menaces
                    _buildListSection(
                      title: 'Menaces',
                      items: _siteSurveyThreats,
                      color: Colors.orange,
                      icon: Icons.warning,
                      onAdd: (text) => setState(() => _siteSurveyThreats.add(text)),
                      onRemove: (index) => setState(() => _siteSurveyThreats.removeAt(index)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            
            _buildAttachments(_siteImages, _siteDocuments, 'site'),
          ],
        ),
      ),
    );
  }

  /// Construit une section de liste (pour SWOT)
  Widget _buildListSection({
    required String title,
    required List<String> items,
    required Color color,
    required IconData icon,
    required Function(String) onAdd,
    required Function(int) onRemove,
  }) {
    final controller = TextEditingController();
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
        const SizedBox(height: 8),
        
        // Liste des éléments
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: items.map((item) => Chip(
            label: Text(item),
            onDeleted: () => onRemove(items.indexOf(item)),
            deleteIcon: const Icon(Icons.close, size: 16),
          )).toList(),
        ),
        const SizedBox(height: 8),
        
        // Champ d'ajout
        TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: 'Ajouter un $title',
            suffixIcon: IconButton(
              icon: const Icon(Icons.add),
              onPressed: () {
                if (controller.text.isNotEmpty) {
                  onAdd(controller.text);
                  controller.clear();
                }
              },
            ),
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (value) {
            if (value.isNotEmpty) {
              onAdd(value);
              controller.clear();
            }
          },
        ),
      ],
    );
  }

  /// Onglet Solution proposée
  Widget _buildProposedSolutionTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKeys[3],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Solution proposée',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Décrivez la solution que vous proposez au client',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            
            // Description
            TextFormField(
              controller: _proposedSolutionDescriptionController,
              decoration: const InputDecoration(
                labelText: 'Description de la solution',
                border: OutlineInputBorder(),
                hintText: 'Décrivez la solution proposée, son fonctionnement, ses avantages...',
                alignLabelWithHint: true,
              ),
              maxLines: 6,
              textInputAction: TextInputAction.newline,
            ),
            const SizedBox(height: 16),
            
            // Justification
            TextFormField(
              controller: _proposedSolutionJustificationController,
              decoration: const InputDecoration(
                labelText: 'Justification',
                border: OutlineInputBorder(),
                hintText: 'Pourquoi cette solution répond aux besoins du client ?',
                alignLabelWithHint: true,
              ),
              maxLines: 4,
              textInputAction: TextInputAction.newline,
            ),
            const SizedBox(height: 16),
            
            // Comparaison
            TextFormField(
              controller: _proposedSolutionComparisonController,
              decoration: const InputDecoration(
                labelText: 'Comparaison avec la solution actuelle',
                border: OutlineInputBorder(),
                hintText: 'Quels sont les améliorations par rapport à la solution existante ?',
                alignLabelWithHint: true,
              ),
              maxLines: 4,
              textInputAction: TextInputAction.newline,
            ),
            const SizedBox(height: 16),
            
            // Avantages
            _buildListSection(
              title: 'Avantages',
              items: _proposedSolutionBenefits,
              color: Colors.green,
              icon: Icons.thumb_up,
              onAdd: (text) => setState(() => _proposedSolutionBenefits.add(text)),
              onRemove: (index) => setState(() => _proposedSolutionBenefits.removeAt(index)),
            ),
            const SizedBox(height: 16),
            
            // Caractéristiques techniques
            _buildListSection(
              title: 'Caractéristiques techniques',
              items: _proposedSolutionFeatures,
              color: Colors.blue,
              icon: Icons.build,
              onAdd: (text) => setState(() => _proposedSolutionFeatures.add(text)),
              onRemove: (index) => setState(() => _proposedSolutionFeatures.removeAt(index)),
            ),
            const SizedBox(height: 16),
            
            // Fournisseurs
            _buildListSection(
              title: 'Fournisseurs impliqués',
              items: _proposedSolutionSuppliers,
              color: Colors.purple,
              icon: Icons.business,
              onAdd: (text) => setState(() => _proposedSolutionSuppliers.add(text)),
              onRemove: (index) => setState(() => _proposedSolutionSuppliers.removeAt(index)),
            ),
            const SizedBox(height: 16),
            
            // Produits
            _buildListSection(
              title: 'Produits proposés',
              items: _proposedSolutionProducts,
              color: Colors.orange,
              icon: Icons.shopping_cart,
              onAdd: (text) => setState(() => _proposedSolutionProducts.add(text)),
              onRemove: (index) => setState(() => _proposedSolutionProducts.removeAt(index)),
            ),
            const SizedBox(height: 16),
            
            // Estimation
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Estimation',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    
                    TextFormField(
                      decoration: const InputDecoration(
                        labelText: 'Coût estimé (€)',
                        border: OutlineInputBorder(),
                        prefixText: '€ ',
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (value) {
                        _proposedSolutionCost = double.tryParse(value) ?? 0;
                      },
                      initialValue: _proposedSolutionCost?.toString() ?? '',
                    ),
                    const SizedBox(height: 12),
                    
                    TextFormField(
                      decoration: const InputDecoration(
                        labelText: 'Durée estimée (jours)',
                        border: OutlineInputBorder(),
                        suffixText: 'jours',
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (value) {
                        _proposedSolutionDuration = int.tryParse(value);
                      },
                      initialValue: _proposedSolutionDuration?.toString() ?? '',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            
            PricingItemsEditor(
              items: _pricingItems,
              onChanged: (items) => setState(() {
                _pricingItems
                  ..clear()
                  ..addAll(items);
              }),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Conditions de l\'offre',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _validityController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Validité de l\'offre',
                        suffixText: 'jours',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _paymentTermsController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Conditions de paiement (une par ligne)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _generalTermsController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Conditions générales',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            _buildAttachments(_solutionImages, _solutionDocuments, 'solution'),
          ],
        ),
      ),
    );
  }

  /// Section « Pièces jointes » (images et documents) d'une rubrique
  Widget _buildAttachments(
    List<ProjectImage> images,
    List<ProjectDocument> documents,
    String category,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
            // Pièces jointes
            const Text(
              'Pièces jointes',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(images, category),
                    icon: const Icon(Icons.image),
                    label: const Text('Ajouter une image'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickDocument(documents, category),
                    icon: const Icon(Icons.insert_drive_file),
                    label: const Text('Ajouter un document'),
                  ),
                ),
              ],
            ),
            if (images.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < images.length; i++)
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.memory(
                            images[i].bytes,
                            width: 96,
                            height: 96,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const SizedBox(
                              width: 96,
                              height: 96,
                              child: Icon(Icons.broken_image),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: InkWell(
                            onTap: () => setState(() => images.removeAt(i)),
                            child: const CircleAvatar(
                              radius: 11,
                              backgroundColor: Colors.black54,
                              child: Icon(Icons.close, size: 14, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
            for (var i = 0; i < documents.length; i++)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.insert_drive_file),
                title: Text(documents[i].name ?? '(sans nom)'),
                subtitle: Text(
                  documents[i].path ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete, size: 16, color: Colors.red),
                  onPressed: () => setState(() => documents.removeAt(i)),
                ),
              ),
      ],
    );
  }

  static const int _maxImageBytes = 3 * 1024 * 1024;

  String _baseName(String path) => path.split(RegExp(r'[\\/]')).last;

  /// Ajoute une image (stockée en base64 dans le projet, limitée à 3 Mo)
  Future<void> _pickImage(List<ProjectImage> images, String category) async {
    final result = await FilePicker.pickFiles(type: FileType.image);
    if (result.isEmpty) return;
    final path = result.first.path;
    if (path == null) return;
    final bytes = await File(path).readAsBytes();
    if (!mounted) return;
    if (bytes.length > _maxImageBytes) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Image trop volumineuse (3 Mo maximum)')),
      );
      return;
    }
    final name = _baseName(path);
    final lower = name.toLowerCase();
    final mime = lower.endsWith('.png')
        ? 'image/png'
        : lower.endsWith('.gif')
            ? 'image/gif'
            : lower.endsWith('.webp')
                ? 'image/webp'
                : 'image/jpeg';
    setState(() {
      images.add(ProjectImage(
        id: const Uuid().v4(),
        name: name,
        base64Data: base64Encode(bytes),
        mimeType: mime,
        sizeBytes: bytes.length,
        addedDate: DateTime.now(),
        category: category,
        position: images.length,
      ));
    });
  }

  /// Ajoute un document (lien vers le fichier local)
  Future<void> _pickDocument(List<ProjectDocument> documents, String category) async {
    final result = await FilePicker.pickFiles();
    if (result.isEmpty) return;
    final path = result.first.path;
    if (path == null) return;
    final name = _baseName(path);
    final lower = name.toLowerCase();
    final type = lower.endsWith('.pdf')
        ? DocumentType.pdf
        : (lower.endsWith('.doc') || lower.endsWith('.docx'))
            ? DocumentType.word
            : (lower.endsWith('.xls') || lower.endsWith('.xlsx'))
                ? DocumentType.excel
                : lower.endsWith('.txt')
                    ? DocumentType.text
                    : DocumentType.other;
    int? size;
    try {
      size = await File(path).length();
    } on FileSystemException {
      size = null;
    }
    if (!mounted) return;
    setState(() {
      documents.add(ProjectDocument(
        id: const Uuid().v4(),
        name: name,
        path: path,
        type: type,
        addedDate: DateTime.now(),
        fileSize: size,
        category: category,
      ));
    });
  }

  /// Onglet Planning (GANTT)
  Widget _buildGanttTab() {
    return Column(
      children: [
        // Barre d'outils
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              ElevatedButton.icon(
                onPressed: () => _addGanttTask(),
                icon: const Icon(Icons.add),
                label: const Text('Ajouter une tâche'),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: () => _showGanttChart(context),
                icon: const Icon(Icons.bar_chart),
                label: const Text('Afficher le GANTT'),
              ),
            ],
          ),
        ),
        
        // Liste des tâches
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _ganttTasks.length,
            itemBuilder: (context, index) {
              return _buildGanttTaskCard(_ganttTasks[index], index);
            },
          ),
        ),
      ],
    );
  }

  /// Construit une carte de tâche GANTT
  Widget _buildGanttTaskCard(GanttTask task, int index) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Indicateur de statut
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Color(task.status?.colorValue ?? 0),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _getGanttStatusIcon(task.status ?? TaskStatus.notStarted),
                    size: 16,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
                
                // Nom et dates
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.name ?? '',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${formatGanttDate(task.startDate)} - ${formatGanttDate(task.endDate)} (${task.durationDays ?? 0} jours)',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Pourcentage de complétion
                if (task.status != TaskStatus.notStarted && task.status != TaskStatus.cancelled) ...[
                  SizedBox(
                    width: 80,
                    child: LinearProgressIndicator(
                      value: (task.completionPercentage ?? 0) / 100,
                      backgroundColor: Colors.grey[200],
                      valueColor: AlwaysStoppedAnimation<Color>(
                        (task.completionPercentage ?? 0) >= 100 
                            ? Colors.green 
                            : Colors.blue,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('${task.completionPercentage}%', style: const TextStyle(fontSize: 12)),
                ],
                
                // Boutons d'action
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit, size: 16),
                      onPressed: () => _editGanttTask(index),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, size: 16, color: Colors.red),
                      onPressed: () => _deleteGanttTask(index),
                    ),
                  ],
                ),
              ],
            ),
            
            if (task.description != null && task.description!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                task.description!,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
            
            if ((task.dependencies ?? []).isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: (task.dependencies ?? []).map((depId) => Chip(
                  label: Text('Dépend de : ${_ganttTasks.where((t) => t.id == depId).map((t) => t.name).firstOrNull ?? depId}', style: const TextStyle(fontSize: 10)),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                )).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Obtient l'icône pour un statut de tâche GANTT
  IconData _getGanttStatusIcon(TaskStatus status) {
    switch (status) {
      case TaskStatus.notStarted:
        return Icons.radio_button_unchecked;
      case TaskStatus.inProgress:
        return Icons.play_arrow;
      case TaskStatus.completed:
        return Icons.check;
      case TaskStatus.delayed:
        return Icons.warning;
      case TaskStatus.cancelled:
        return Icons.cancel;
      case TaskStatus.onHold:
        return Icons.pause;
    }
  }

  /// Ajoute une tâche GANTT
  Future<void> _addGanttTask() async {
    final result = await showGanttTaskDialog(
      context,
      others: _ganttTasks,
      position: _ganttTasks.length,
    );
    if (result != null && mounted) {
      setState(() {
        _ganttTasks.add(result);
      });
    }
  }

  /// Édite une tâche GANTT
  Future<void> _editGanttTask(int index) async {
    final current = _ganttTasks[index];
    final result = await showGanttTaskDialog(
      context,
      task: current,
      others: _ganttTasks.where((t) => t.id != current.id).toList(),
      position: index,
    );
    if (result != null && mounted) {
      setState(() {
        _ganttTasks[index] = result;
      });
    }
  }

  /// Supprime une tâche GANTT (et les dépendances qui y renvoient)
  void _deleteGanttTask(int index) {
    final removedId = _ganttTasks[index].id;
    setState(() {
      _ganttTasks.removeAt(index);
      if (removedId != null) {
        for (var i = 0; i < _ganttTasks.length; i++) {
          final deps = _ganttTasks[i].dependencies ?? const <String>[];
          if (deps.contains(removedId)) {
            _ganttTasks[i] = _ganttTasks[i].copyWith(
              dependencies: deps.where((d) => d != removedId).toList(),
            );
          }
        }
      }
    });
  }

  /// Affiche le diagramme de GANTT
  Future<void> _showGanttChart(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => GanttChartView(
          tasks: _ganttTasks,
          isReadOnly: false,
          onTasksChanged: (tasks) => setState(() {
            _ganttTasks
              ..clear()
              ..addAll(tasks);
          }),
        ),
      ),
    );
  }
}
