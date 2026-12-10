import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sebae/modules/assessment/index.dart';
import 'package:sebae/modules/assessment/services/word_form_builder.dart';
// ignore: depend_on_referenced_packages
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
}
