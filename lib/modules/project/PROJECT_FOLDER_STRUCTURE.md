# Structure des dossiers des projets

## Nouvelle structure (à partir de cette version)

Les dossiers des projets sont maintenant organisés selon la structure suivante :

```
[Chemin de base configuré]/YYYY/trigrammeIV/Nom_du_projet/
├── 01 - Consultation client/
├── 02 - Visites site/
├── 03 - Éléments fournisseurs & sous-traitants/
├── 04 - Plans & Notices/
├── 05 - Calcul Coûts/
├── 06 - Dossiers Techniques & Quotation/
├── 07 - Cdes & Ordres d'Achats/
├── 08 - Livraison - Réception - MES/
└── 09 - Contrat/
```

Où :
- **Chemin de base configuré** : Par défaut `C:\Users\72904\OneDrive - Grundfos\1 - Service\4 - PROJET - INSTALL` (configurable via les paramètres)
- **YYYY** : Année en cours (ex: 2024)
- **trigrammeIV** : Les 3 premiers caractères de l'IV (Identifiant Unique) du projet, en majuscules (ex: ABC)
- **Nom_du_projet** : Nom de l'affaire du projet

## Configuration

Le chemin de base peut être configuré via le dialogue des paramètres du module Projet.

### Utilisation du dialogue de configuration

```dart
import 'package:sebae/modules/project/widgets/project_settings_dialog.dart';

// Pour afficher le dialogue de configuration
ProjectSettingsDialog.show(
  context,
  title: 'Paramètres des projets',
  onSaved: () {
    // Callback après sauvegarde
    print('Paramètres sauvegardés');
  },
);
```

### Accès programmatique au chemin de base

```dart
import 'package:sebae/modules/project/services/project_settings_service.dart';

final settings = ProjectSettingsService.instance;
settings.ensureInitialized();

// Obtenir le chemin de base
String? basePath = settings.baseProjectsPath;

// Obtenir le chemin de base avec la valeur par défaut
String basePathWithDefault = settings.getBaseProjectsPathWithDefault();

// Définir le chemin de base
settings.baseProjectsPath = 'C:\\Nouveau\\Chemin\\De\\Base';

// Ou via une méthode asynchrone
await settings.saveBaseProjectsPath('C:\\Nouveau\\Chemin\\De\\Base');
```

## Migration des projets existants

Les projets existants qui ont déjà des `folderPaths` définis continueront à utiliser leur structure actuelle. La nouvelle structure ne s'applique qu'aux nouveaux projets créés après cette mise à jour.

## Architecture des dossiers

La liste des sous-dossiers standard est définie dans `FileStorageService.standardFolders` et comprend :

1. 01 - Consultation client
2. 02 - Visites site
3. 03 - Éléments fournisseurs & sous-traitants
4. 04 - Plans & Notices
5. 05 - Calcul Coûts
6. 06 - Dossiers Techniques & Quotation
7. 07 - Cdes & Ordres d'Achats
8. 08 - Livraison - Réception - MES
9. 09 - Contrat

## Exemple complet

Pour un projet avec :
- Chemin de base : `C:\Users\72904\OneDrive - Grundfos\1 - Service\4 - PROJET - INSTALL`
- IV : `ABC123`
- Nom de l'affaire : `Installation Pompes Grundfos`
- Année : 2024

Le chemin du dossier racine sera :
```
C:\Users\72904\OneDrive - Grundfos\1 - Service\4 - PROJET - INSTALL\2024\ABC\Installation_Pompes_Grundfos
```

Et les documents de la consultation client seront stockés dans :
```
C:\Users\72904\OneDrive - Grundfos\1 - Service\4 - PROJET - INSTALL\2024\ABC\Installation_Pompes_Grundfos\01 - Consultation client
```
