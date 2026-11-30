# Module Gestion de Projet

Ce module permet de créer et gérer des projets complets avec les fonctionnalités suivantes :

## Fonctionnalités

### 1. Identification du projet
- **IV** (Ingénieur des Ventes)
- **Client**
- **Nom de l'affaire**
- **Numéro de projet** (optionnel)
- **Référence client** (optionnel)
- **Date de création** (automatique)
- **Statut** (Brouillon, En cours, En attente de validation, Validé, En implémentation, Terminé, Annulé, Archivé)
- **Priorité** (Faible, Moyenne, Élevée, Critique)
- **Dates de début et fin prévues**

### 2. Objectif du projet
- Description textuelle détaillée des objectifs du projet

### 3. État des lieux de la solution en place
- **Description** textuelle complète
- **Images** : Stockées en base64 dans la BDD (Hive)
- **Documents** : Liens vers les documents (pas de stockage du contenu)
- **Visite du site** :
  - Nom du site
  - Adresse du site
  - Contact sur place
  - Date de visite
- **Analyse SWOT** :
  - Forces
  - Faiblesses
  - Opportunités
  - Menaces

### 4. Solution proposée
- **Description** de la solution
- **Avantages**
- **Caractéristiques techniques**
- **Fournisseurs impliqués**
- **Produits proposés**
- **Justification**
- **Comparaison avec la solution actuelle**
- **Images** : Stockées en base64 dans la BDD
- **Documents** : Liens vers les documents
- **Estimation** :
  - Coût estimé
  - Durée estimée (en jours)

### 5. Proposition tarifaire et planning
- **Proposition tarifaire** :
  - Titre
  - Description
  - Éléments tarifaires (Produit, Service, Main d'oeuvre, Matériel, Sous-traitance, Autre)
  - Calcul automatique : HT, TVA, TTC
  - Conditions de paiement
  - Validité de l'offre
- **Planning** :
  - Diagramme de GANTT
  - Tâches avec :
    - Nom
    - Description
    - Date de début/fin
    - Statut (Non commencé, En cours, Terminée, En retard, Annulée, En attente)
    - Pourcentage de complétion
    - Responsable
    - Catégorie
    - Couleur personnalisée
    - Dépendances
    - Sous-tâches

## Architecture des dossiers

Lors de la création d'un projet, le module crée automatiquement une architecture de dossiers standard :

```
[Nom du projet]/
├── 01 - Consultation client
├── 02 - Visites site
├── 03 - Éléments fournisseurs & sous-traitants
├── 04 - Plans & Notices
├── 05 - Calcul Coûts
├── 06 - Dossiers Techniques & Quotation
├── 07 - Cdes & Ordres d'Achats
├── 08 - Livraison - Réception - MES
└── 09 - Contrat
```

## Stockage des données

### Images
- Stockées en **base64** dans la BDD (Hive)
- Affichage direct dans l'application
- Pas de dépendance à un serveur distant

### Documents
- Seuls les **liens/chemins** sont stockés
- Les fichiers physiques sont copiés dans l'arborescence du projet
- Formats supportés : PDF, Word, Excel, TXT, etc.

### Projets
- Stockés dans **Hive** (base de données NoSQL locale)
- Adaptateurs Hive créés pour tous les modèles
- Persistance automatique

## Vues

1. **`project_list.dart`** : Liste de tous les projets avec recherche, filtrage et tri
2. **`project_form.dart`** : Formulaire de création/édition de projet (onglets)
3. **`project_detail.dart`** : Détail complet d'un projet
4. **`gantt_chart_view.dart`** : Diagramme de GANTT interactif

## Services

1. **`project_service.dart`** : Service principal pour la gestion des projets (CRUD)
2. **`file_storage_service.dart`** : Service pour la gestion des fichiers et dossiers
3. **`project_adapters.dart`** : Adaptateurs Hive pour la persistance

## Modèles

- **`project.dart`** : Modèle principal du projet
- **`project_identification.dart`** : Identification du projet
- **`project_document.dart`** : Document associé
- **`project_image.dart`** : Image associée
- **`site_survey.dart`** : État des lieux
- **`proposed_solution.dart`** : Solution proposée
- **`pricing_proposal.dart`** : Proposition tarifaire
- **`pricing_item.dart`** : Élément de la proposition tarifaire
- **`gantt_task.dart`** : Tâche du diagramme de GANTT

## Intégration

### Ajout à l'application

1. **Importer le module** :
```dart
import 'modules/project/project_module.dart';
```

2. **Initialiser le module** (dans `main.dart`) :
```dart
final projectService = ProjectModule.createProjectService();
await projectService.init();
```

3. **Ajouter le module à MultiProvider** :
```dart
MultiProvider(
  providers: [
    ChangeNotifierProvider.value(value: projectService),
    // ... autres providers
  ],
  child: const SebaeApp(),
)
```

4. **Ajouter la route** :
```dart
MaterialApp(
  routes: {
    ...ProjectModule.routes,
    // ... autres routes
  },
)
```

5. **Ajouter au menu** :
```dart
ProjectModule.buildMenuItem(context)
```

## Utilisation

### Créer un nouveau projet
```dart
final project = await projectService.createProject(
  iv: 'IV001',
  client: 'Société XYZ',
  affairName: 'Projet de modernisation',
  objective: 'Moderniser le système existant',
);
```

### Créer les dossiers du projet
```dart
final updatedProject = await projectService.createProjectFolders(
  projectId: project.id,
  basePath: '/chemin/vers/dossier', // optionnel
);
```

### Ajouter une image
```dart
final image = ProjectImage.fromBytes(
  bytes: imageBytes,
  name: 'photo_site.jpg',
  mimeType: 'image/jpeg',
  category: 'site_survey',
);

final updatedProject = await projectService.addSiteSurveyImage(
  projectId: project.id,
  image: image,
);
```

### Ajouter un document
```dart
final document = ProjectDocument(
  name: 'catalogue.pdf',
  path: '/chemin/vers/catalogue.pdf',
  type: DocumentType.pdf,
  category: 'technical',
);

final updatedProject = await projectService.addSiteSurveyDocument(
  projectId: project.id,
  document: document,
);
```

## Dépendances

Le module utilise les packages suivants :
- `flutter`
- `provider` (pour le state management)
- `hive` et `hive_flutter` (pour la persistance)
- `shared_preferences` (pour le stockage simple)
- `path` et `path_provider` (pour la gestion des chemins)
- `open_filex` (pour ouvrir les dossiers/fichiers)
- `uuid` (pour générer des IDs uniques)
- `equatable` (pour la comparaison d'objets)

## Todolist pour les prochaines versions

- [ ] Implémenter l'ajout d'images via `file_picker`
- [ ] Implémenter l'ajout de documents via `file_picker`
- [ ] Implémenter un éditeur de texte riche pour les descriptions
- [ ] Ajouter l'export PDF de la proposition tarifaire
- [ ] Ajouter l'export du diagramme de GANTT en image
- [ ] Implémenter les dépendances entre tâches dans le GANTT
- [ ] Ajouter des notifications pour les échéances
- [ ] Implémenter la synchronisation avec un serveur (optionnel)

## Structure des fichiers

```
lib/modules/project/
├── README.md
├── index.dart
├── project_module.dart
├── models/
│   ├── index.dart
│   ├── project.dart
│   ├── project_identification.dart
│   ├── project_document.dart
│   ├── project_image.dart
│   ├── site_survey.dart
│   ├── proposed_solution.dart
│   ├── pricing_proposal.dart
│   ├── pricing_item.dart
│   └── gantt_task.dart
├── services/
│   ├── index.dart
│   ├── project_service.dart
│   ├── file_storage_service.dart
│   └── project_adapters.dart
├── views/
│   ├── index.dart
│   ├── project_list.dart
│   ├── project_form.dart
│   ├── project_detail.dart
│   └── gantt_chart_view.dart
└── widgets/
    ├── index.dart
    └── (widgets personnalisés)
```

## Contact

Pour toute question ou suggestion concernant ce module, contactez l'équipe de développement.
