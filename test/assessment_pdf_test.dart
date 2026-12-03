import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sebae/modules/assessment/index.dart';
import 'package:sebae/modules/assessment/views/response_pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('le PDF accepte tous les types et de longues réponses', () async {
    final questions = [
      for (final type in QuestionType.values) Question.blank(type),
    ];
    final longText = Question(text: 'Long ’œ — texte', type: QuestionType.text);
    final longTable = Question(
      text: 'Tableau',
      type: QuestionType.table,
      columns: const [TableColumn(name: 'A', type: QuestionType.text)],
    );
    final structure = AssessmentStructure(
      title: 'Évaluation',
      themes: [
        FormSection(
          id: 's',
          title: 'Section',
          questions: [...questions, longText, longTable],
        ),
      ],
    );
    final response = UserAssessment(userId: 'u', templateId: 't', ivName: 'IV')
      ..setAnswer('s', longText.id, TextAnswer('Une ligne de réponse.\n' * 200))
      ..setAnswer(
        's',
        longTable.id,
        TableAnswer([
          for (var i = 0; i < 120; i++) {'A': 'Ligne $i'},
        ]),
      )
      ..notes = 'Plan d’actions';
    response.comments[longText.id] = 'Très bien';

    for (final withEvaluation in [false, true]) {
      final bytes = await buildResponsePdf(
        structure,
        response,
        withEvaluation: withEvaluation,
      );
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    }
  });
}
