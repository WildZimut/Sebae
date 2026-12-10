# Template Word pour l'export des évaluations

## 📋 Instructions

Pour activer l'export en Word (DOCX) modifiable :

1. **Créez un template Word** dans Microsoft Word avec :
   - Onglet **Développeur** activé (Fichier → Options → Personnaliser le ruban)
   - Des **Content Controls** pour les champs modifiables :
     - Zone de texte (Rich Text Content Control)
     - Cases à cocher (Checkbox Content Control)
     - Listes déroulantes (Dropdown List Content Control)

2. **Exemple de structure recommandée** :
   ```
   ÉVALUATION - [NOM]
   
   INFORMATIONS GÉNÉRALES
   Nom du répondant : [Zone de texte]
   Date : [Zone de texte]
   
   QUESTIONS
   Question 1 : [Texte de la question]
   Réponse : [Zone de texte]
   
   Question 2 : [Texte de la question]
   - [ ] Option A
   - [ ] Option B
   
   SCORES
   Score total : [Zone de texte] / [Zone de texte]
   
   COMMENTAIRES
   [Zone de texte multligne]
   ```

3. **Enregistrez le template** comme : `assessment_template.docx`

4. **Placez-le** dans ce dossier : `lib/modules/assessment/templates/`

5. **Ajoutez-le aux assets** dans `pubspec.yaml` :
   ```yaml
   flutter:
     assets:
       - lib/modules/assessment/templates/
   ```

## 💡 Astuce

Pour créer rapidement un template :
1. Ouvrez Word
2. Activez l'onglet Développeur
3. Ajoutez des contrôles de contenu
4. Enregistrez comme .docx
5. Copiez-le dans ce dossier

Le service `AssessmentWordExportService` copiera ce template et l'ouvrira avec les noms de fichiers appropriés.

## ⚠️ Important

- Le template DOIT s'appeler exactement : `assessment_template.docx`
- Les Content Controls doivent être configurés correctement
- Testez le template en l'ouvrant et en vérifiant que tous les champs sont modifiables
