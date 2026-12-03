# Module Assessment IV

Évaluation des commerciaux (IV) avec des formulaires proches de Microsoft Forms.
Tout est stocké en local (`SharedPreferences`) ; les réponses sont saisies sur ce poste.

- **Formulaires** : sections, 11 types de questions, branchement, points et bonnes réponses.
- **Réponses** : une section par page, brouillon automatique, contrôle des champs.
- **Évaluation** : notes automatiques, notes manuelles et commentaires.
- **Synthèse** : tableau commercial × section, export CSV.

Les clés de stockage et le format JSON restent compatibles avec la version précédente.

```
models/    données et sérialisation
services/  stockage (formulaires, réponses) et règles (scoring_service)
views/     accueil, éditeur, remplissage, évaluation, synthèse
widgets/   saisie des réponses
```
