import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sebae/modules/assessment/index.dart';
import 'package:sebae/modules/assessment/services/word_form_builder.dart';
import 'package:sebae/modules/assessment/services/word_form_reader.dart';
import 'package:xml/xml.dart';

String _file(Archive archive, String name) =>
    utf8.decode(archive.findFile(name)!.content as List<int>);

void main() {
  test('le DOCX est valide et contient les contrôles de formulaire', () {
    final questions = [
      for (final type in QuestionType.values) Question.blank(type),
    ];
    final other = Question(
      text: 'Choix & "autre" <test>',
      type: QuestionType.select,
      options: const ['A', 'B'],
      allowOther: true,
    );
    final conditional = Question(
      text: 'Conditionnelle',
      type: QuestionType.text,
      showIfQuestionId: questions.first.id,
      showIfValues: const ['x'],
    );
    final structure = AssessmentStructure(
      title: 'Évaluation',
      description: 'Description',
      themes: [
        FormSection(
          id: 's',
          title: 'Section',
          questions: [...questions, other, conditional],
        ),
      ],
    );

    for (final response in [
      null,
      UserAssessment(userId: 'u', templateId: 't', ivName: 'IV')
        ..setAnswer('s', other.id, SelectAnswer('A'))
        ..setAnswer('s', questions[3].id, SelectAnswer('Option 1')),
    ]) {
      final bytes = WordFormBuilder(structure, response: response).build();
      final archive = ZipDecoder().decodeBytes(bytes);
      for (final name in [
        '[Content_Types].xml',
        '_rels/.rels',
        'word/document.xml',
        'word/_rels/document.xml.rels',
        'word/styles.xml',
        'word/settings.xml',
        'word/footer1.xml',
      ]) {
        // Lève une exception si le XML est mal formé.
        XmlDocument.parse(_file(archive, name));
      }
      final document = _file(archive, 'word/document.xml');
      expect(document, contains('<w14:checkbox>'));
      expect(document, contains('<w:dropDownList>'));
      expect(document, contains('<w:date'));
      expect(document, contains('<w:text'));
      expect(document, contains('Choix &amp; &quot;autre&quot; &lt;test&gt;'));
      expect(document, contains('À renseigner uniquement'));

      // Les identifiants de contrôles sont uniques.
      final ids = RegExp(r'<w:id w:val="(\d+)"/>')
          .allMatches(document)
          .map((m) => m.group(1))
          .toList();
      expect(ids.toSet().length, ids.length);
    }
  });

  test('un export complété se relit sans perte (aller-retour)', () {
    final text = Question(text: 'Texte', type: QuestionType.text);
    final number = Question(text: 'Nombre', type: QuestionType.number);
    final yesNo = Question(text: 'Oui/Non', type: QuestionType.boolean);
    final single = Question(
      text: 'Unique',
      type: QuestionType.select,
      options: const ['A', 'B', 'C'],
      allowOther: true,
    );
    final multi = Question(
      text: 'Multiple',
      type: QuestionType.multiselect,
      options: const ['X', 'Y', 'Z'],
    );
    final scale = Question(
      text: 'Echelle',
      type: QuestionType.scale,
      min: 1,
      max: 5,
    );
    final ranking = Question(
      text: 'Classement',
      type: QuestionType.ranking,
      options: const ['P', 'Q', 'R'],
    );
    final likert = Question(
      text: 'Likert',
      type: QuestionType.likert,
      statements: const ['S1', 'S2'],
      options: const ['Non', 'Oui'],
    );
    final table = Question(
      text: 'Tableau',
      type: QuestionType.table,
      columns: const [
        TableColumn(name: 'Nom', type: QuestionType.text),
        TableColumn(name: 'Qté', type: QuestionType.number),
      ],
    );
    final structure = AssessmentStructure(
      title: 'Aller-retour',
      themes: [
        FormSection(
          id: 's',
          title: 'Section',
          questions: [text, number, yesNo, single, multi, scale, ranking, likert, table],
        ),
      ],
    );

    final original = UserAssessment(
      userId: 'u',
      templateId: 't',
      ivName: 'Jean Dupont',
      assessmentDate: DateTime(2026, 12, 10),
    )
      ..setAnswer('s', text.id, TextAnswer('Ligne 1\nLigne 2 & <b>'))
      ..setAnswer('s', number.id, NumberAnswer(12.5))
      ..setAnswer('s', yesNo.id, BooleanAnswer(false))
      ..setAnswer('s', single.id, SelectAnswer('Autre choix'))
      ..setAnswer('s', multi.id, MultiSelectAnswer(['X', 'Z']))
      ..setAnswer('s', scale.id, ScaleAnswer(4))
      ..setAnswer('s', ranking.id, RankingAnswer({'P': 2, 'Q': 1, 'R': 3}))
      ..setAnswer('s', likert.id, LikertAnswer({'S1': 'Oui', 'S2': 'Non'}))
      ..setAnswer(
        's',
        table.id,
        TableAnswer([
          {'Nom': 'Pompe', 'Qté': 3},
          {'Nom': 'Vanne', 'Qté': 10},
        ]),
      );

    final bytes = WordFormBuilder(structure, response: original).build();
    final meta = WordFormReader.readMeta(bytes);
    expect(meta.assessmentId, original.assessmentId);
    expect(meta.templateId, 't');

    final result = WordFormReader.read(bytes, structure, templateId: 't');
    expect(result.warnings, isEmpty);
    expect(result.response.ivName, 'Jean Dupont');
    expect(result.response.assessmentDate, DateTime(2026, 12, 10));
    expect(result.answered, 9);
    for (final q in structure.allQuestions) {
      expect(
        result.response.answers[q.id]?.toJson(),
        original.answers[q.id]!.toJson(),
        reason: q.text,
      );
    }

    // Un formulaire vierge ne produit aucune réponse.
    final blank = WordFormReader.read(
      WordFormBuilder(structure).build(),
      structure,
    );
    expect(blank.answered, 0);
  });
}
