# 📄 Instructions pour créer le template Word des évaluations

## 🎯 Objectif
Créer un template Word (`.docx`) qui servira de base pour les exports des évaluations. Ce template contiendra des **champs modifiables** pour que l'utilisateur puisse le remplir directement dans Word.

---

## 📋 Prérequis
- Microsoft Word (2007 ou plus récent)
- Activer l'onglet **Développeur** dans Word

### Pour activer l'onglet Développeur :
1. Ouvrir Word
2. Aller dans : Fichier → Options → Personnaliser le ruban
3. Cocher **"Développeur"** dans la colonne de droite
4. Valider

---

## 🏗️ Création du template

### Étape 1 : Créer un nouveau document Word
Ouvrez Word et créez un nouveau document vide.

### Étape 2 : Ajouter l'en-tête
Ajoutez un en-tête avec le logo de l'entreprise (si applicable) et un titre comme :
```
ÉVALUATION - [NOM DE L'ÉVALUATION]
```

### Étape 3 : Ajouter les champs de base

#### Section "Informations générales"
```
Nom du répondant : [Zone de texte modifiable]
Date : [Zone de texte modifiable]
Évaluation : [Zone de texte modifiable]
```

#### Pour ajouter une zone de texte modifiable :
1. Allez dans l'onglet **Développeur**
2. Cliquez sur **"Texte enrichi"** (Rich Text Content Control)
3. Donnez-lui une taille adaptée

### Étape 4 : Ajouter les sections de questions

#### Pour chaque question de l'évaluation :
```
[Titre de la section]

Question 1 : [Texte de la question]
Réponse : [Zone de texte modifiable]

Question 2 : [Texte de la question]
Réponse : [Zone de texte modifiable]
```

#### Pour les questions à choix multiples :
```
Question : [Texte de la question]
- [ ] Option 1 (case à cocher)
- [ ] Option 2 (case à cocher)
- [ ] Option 3 (case à cocher)
```

#### Pour ajouter des cases à cocher :
1. Onglet **Développeur**
2. Cliquez sur **"Case à cocher"** (Check Box Content Control)
3. Répétez pour chaque option

### Étape 5 : Ajouter les sections de scores
```
SCORES

Score total : [Zone de texte modifiable] / [Zone de texte modifiable]
Score moyen : [Zone de texte modifiable]

[Nom de la section] : [Zone de texte modifiable] / [Zone de texte modifiable]
```

### Étape 6 : Ajouter une section de commentaires
```
COMMENTAIRES

[Zone de texte modifiable sur plusieurs lignes]
```

#### Pour ajouter une zone de texte multligne :
1. Onglet **Développeur**
2. Cliquez sur **"Texte enrichi"**
3. Faites glisser pour agrandir la zone
4. Activez **"Autoriser plusieurs paragraphes"** dans les propriétés

### Étape 7 : Ajouter des listes déroulantes (optionnel)
Pour les questions avec des choix prédéfinis :

```
Niveau de satisfaction : [Liste déroulante]
```

#### Pour ajouter une liste déroulante :
1. Onglet **Développeur**
2. Cliquez sur **"Liste déroulante"** (Dropdown List Content Control)
3. Cliquez sur **"Propriétés"**
4. Ajoutez les choix (ex: Très satisfait, Satisfait, Neutre, Insatisfait, Très insatisfait)
5. Validez

---

## 🔧 Propriétés des contrôles de contenu

Pour personnaliser un contrôle de contenu :
1. Cliquez dessus
2. Cliquez sur **"Propriétés"** dans l'onglet Développeur
3. Vous pouvez modifier :
   - Le titre (identifiant)
   - Le type de contenu
   - Le format
   - Les options de validation

---

## 💡 Conseils pour un bon template

1. **Utilisez des styles cohérents** :
   - Titre 1 pour les sections principales
   - Titre 2 pour les sous-sections
   - Texte normal pour le contenu

2. **Ajoutez des instructions** :
   - "Veuillez remplir ce formulaire"
   - "Les champs en gris sont modifiables"

3. **Protégez le document** (optionnel) :
   - Révisez → Restreindre la modification
   - Autoriser uniquement la modification dans les champs de formulaire
   - Cela empêche l'utilisateur de modifier la structure

4. **Testez le template** :
   - Enregistrez comme template (.dotx) ou document (.docx)
   - Ouvrez-le et vérifiez que tous les champs sont modifiables

---

## 📁 Emplacement du template

1. Créez votre template Word et enregistrez-le comme :
   ```
   assessment_template.docx
   ```

2. Placez-le dans le dossier :
   ```
   lib/modules/assessment/templates/assessment_template.docx
   ```

3. Ajoutez-le aux assets dans `pubspec.yaml` :
   ```yaml
   flutter:
     assets:
       - lib/modules/assessment/templates/
   ```

---

## 🎨 Exemple de structure complète

```
┌─────────────────────────────────────────────────────────┐
│                    [LOGO]                                │
│              ÉVALUATION - [TITRE]                        │
├─────────────────────────────────────────────────────────┤
│                                                             │
│  INFORMATIONS GÉNÉRALES                                   │
│  ┌─────────────────────────────────────────────────────┐ │
│  │ Nom du répondant : [Zone de texte]                   │ │
│  │ Date : [Zone de texte]                                │ │
│  │ Évaluation : [Zone de texte]                         │ │
│  └─────────────────────────────────────────────────────┘ │
│                                                             │
│  QUESTIONS                                                 │
│  ┌─────────────────────────────────────────────────────┐ │
│  │ [Titre de la section]                               │ │
│  │                                                     │ │
│  │ Question 1 : [Texte de la question]                  │ │
│  │ Réponse : [Zone de texte]                            │ │
│  │                                                     │ │
│  │ Question 2 : [Texte de la question]                  │ │
│  │ - [ ] Option A                                       │ │
│  │ - [ ] Option B                                       │ │
│  │ - [ ] Option C                                       │ │
│  └─────────────────────────────────────────────────────┘ │
│                                                             │
│  SCORES                                                   │
│  ┌─────────────────────────────────────────────────────┐ │
│  │ Score total : [Zone de texte] / [Zone de texte]      │ │
│  │ Score moyen : [Zone de texte]                       │ │
│  └─────────────────────────────────────────────────────┘ │
│                                                             │
│  COMMENTAIRES                                             │
│  ┌─────────────────────────────────────────────────────┐ │
│  │ [Zone de texte multligne]                            │ │
│  │                                                     │ │
│  │                                                     │ │
│  └─────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────┘
```

---

## 🔍 Vérification finale

Avant d'utiliser le template :
1. Ouvrez-le dans Word
2. Vérifiez que tous les champs sont bien modifiables
3. Essayez de remplir un champ et sauvegardez
4. Rouvrez le fichier pour vérifier que les modifications sont conservées

---

## 📞 Support

Si vous avez des questions sur la création du template, vous pouvez :
- Consulter la documentation officielle Microsoft sur les Content Controls
- Utiliser l'aide intégrée de Word (F1)
- Me demander des précisions sur des points spécifiques

---

## 📌 Notes techniques

### Types de Content Controls disponibles :
- **Texte enrichi** : Zone de texte simple ou multligne
- **Texte simple** : Zone de texte sur une seule ligne
- **Case à cocher** : Case à cocher
- **Liste déroulante** : Menu déroulant avec choix prédéfinis
- **Date** : Sélecteur de date
- **Image** : Zone pour insérer une image
- **Répétiteur** : Section répétable

### Limites :
- Les Content Controls ne sont pas compatibles avec les très anciennes versions de Word (< 2007)
- Certains logiciels alternatifs (LibreOffice, etc.) peuvent ne pas gérer parfaitement les Content Controls
- Pour une compatibilité maximale, utilisez le format `.docx` (et non `.doc`)

---

## ✅ Résumé

1. ✅ Activez l'onglet Développeur dans Word
2. ✅ Créez un nouveau document avec la structure souhaitée
3. ✅ Ajoutez des Content Controls pour les champs modifiables
4. ✅ Enregistrez comme `assessment_template.docx`
5. ✅ Placez-le dans `lib/modules/assessment/templates/`
6. ✅ Ajoutez-le aux assets dans `pubspec.yaml`

**Résultat :** vos utilisateurs pourront exporter les évaluations en Word et les modifier directement ! 🎯
