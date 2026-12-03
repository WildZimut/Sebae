import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sebae/modules/assessment/index.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<(AssessmentTemplateService, UserAssessmentService)> _services() async {
  final templates = AssessmentModule.createTemplateService();
  final responses = AssessmentModule.createAssessmentService(templates);
  await responses.init();
  return (templates, responses);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('le modèle par défaut est chargé avec ses lignes de tableau', () async {
    final (templates, _) = await _services();
    final structure = templates.templates.single.structure;
    expect(structure.themes.length, 10);
    final table = structure.allQuestions.firstWhere(
      (q) => q.type == QuestionType.table && q.rows!.isNotEmpty,
    );
    expect(table.rows!.length, 4);
    expect(table.columns!.last.scaleMax, 10);
  });

  test('les réponses de tous types survivent à un rechargement', () async {
    final (templates, responses) = await _services();
    final questions = [
      for (final type in QuestionType.values) Question.blank(type),
    ];
    final template = AssessmentTemplate(
      name: 'Test',
      structure: AssessmentStructure(
        title: 'Test',
        themes: [FormSection(id: 's', title: 'S', questions: questions)],
      ),
    );
    await templates.save(template);

    Answer sample(QuestionType t) => switch (t) {
      QuestionType.text || QuestionType.date => const TextAnswer('2026-01-02'),
      QuestionType.number => const NumberAnswer(4.5),
      QuestionType.boolean => const BooleanAnswer(true),
      QuestionType.select => const SelectAnswer('Option 1'),
      QuestionType.multiselect => const MultiSelectAnswer(['Option 1']),
      QuestionType.checkbox => const CheckboxAnswer(['Option 2']),
      QuestionType.scale || QuestionType.rating => const ScaleAnswer(3),
      QuestionType.ranking => const RankingAnswer({'Option 1': 1}),
      QuestionType.likert => const LikertAnswer({'Énoncé 1': 'Peu'}),
      QuestionType.table => const TableAnswer([
        {'Élément': 'CRM'},
      ]),
    };

    final response = UserAssessment(userId: 'u', templateId: template.id);
    for (final q in questions) {
      response.setAnswer('s', q.id, sample(q.type));
    }
    await responses.save(response);

    final (_, reloaded) = await _services();
    final read = reloaded.get(response.assessmentId)!;
    for (final q in questions) {
      expect(read.answers[q.id], sample(q.type), reason: q.type.name);
    }
  });

  test('une réponse enregistrée par l’ancienne version est relue', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'user_assessment_u_a': jsonEncode({
        'userId': 'u',
        'assessmentId': 'a',
        'templateId': '',
        'status': 'completed',
        'themeResponses': [
          {
            'themeId': 'theme_001',
            'responses': [
              {
                'questionId': 'q_001_02',
                'answer': {'value': 'Variateurs'},
                'lastModified': '2026-01-01T00:00:00.000',
              },
            ],
          },
        ],
      }),
    });
    final (_, responses) = await _services();
    expect(
      responses.get('a')!.answers['q_001_02'],
      const TextAnswer('Variateurs'),
    );
  });

  test('notation automatique, manuelle et branchement', () {
    final yesNo = Question(
      id: 'a',
      text: 'A ?',
      type: QuestionType.boolean,
      points: 2,
      correctAnswers: const ['true'],
    );
    final why = Question(
      id: 'b',
      text: 'Pourquoi ?',
      type: QuestionType.text,
      required: true,
      points: 3,
      showIfQuestionId: 'a',
      showIfValues: const ['false'],
    );
    final structure = AssessmentStructure(
      title: 'T',
      themes: [FormSection(id: 's', title: 'S', questions: [yesNo, why])],
    );
    final response = UserAssessment(userId: 'u', templateId: 't')
      ..setAnswer('s', 'a', const BooleanAnswer(true));

    expect(Scoring.isVisible(why, structure, response.answers), isFalse);
    expect(Scoring.total(structure, response).earned, 2);
    expect(Scoring.total(structure, response).max, 2);

    response.setAnswer('s', 'a', const BooleanAnswer(false));
    expect(Scoring.isVisible(why, structure, response.answers), isTrue);
    expect(Scoring.validate(why, null), isNotNull);
    expect(Scoring.total(structure, response).pending, 1);

    response.manualScores['b'] = 1.5;
    expect(Scoring.total(structure, response).earned, 1.5);
    expect(Scoring.total(structure, response).max, 5);
  });

  test('l’export CSV neutralise les formules', () {
    expect(Scoring.csv([
      ['=1+1', '-3'],
    ]), '﻿"\'=1+1";"-3"');
  });
}
