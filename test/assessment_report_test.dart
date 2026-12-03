import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sebae/modules/assessment/index.dart';
import 'package:sebae/modules/assessment/views/report_pdf.dart';
import 'package:sebae/modules/assessment/views/report_tab.dart';

final _tools = Question(
  id: 'tools',
  text: 'Satisfaction des outils',
  type: QuestionType.table,
  columns: const [
    TableColumn(name: 'Outil', type: QuestionType.text),
    TableColumn(name: 'Note', type: QuestionType.scale),
  ],
  rows: const [
    {'Outil': 'CRM'},
    {'Outil': 'Devis'},
  ],
);

AssessmentStructure _structure() => AssessmentStructure(
  title: 'Évaluation',
  themes: [
    FormSection(
      id: 's',
      title: 'Besoins',
      questions: [
        for (final type in QuestionType.values)
          if (type != QuestionType.table) Question.blank(type),
        _tools,
        Question.blank(QuestionType.table),
      ],
    ),
  ],
);

/// Douze commerciaux, pour couvrir le découpage de la carte de chaleur.
List<UserAssessment> _responses(AssessmentStructure structure) => [
  for (var i = 0; i < 12; i++)
    () {
      final response = UserAssessment(
        userId: 'u$i',
        templateId: 't',
        ivName: 'IV $i',
        status: AssessmentStatus.completed,
      );
      for (final q in structure.allQuestions) {
        final Answer answer = switch (q.type) {
          QuestionType.text || QuestionType.date => const TextAnswer('Besoin'),
          QuestionType.number => NumberAnswer(i),
          QuestionType.boolean => BooleanAnswer(i.isEven),
          QuestionType.select => const SelectAnswer('Option 1'),
          QuestionType.multiselect => const MultiSelectAnswer([
            'Option 2',
            'Autre idée',
          ]),
          QuestionType.checkbox => const CheckboxAnswer(['Option 1']),
          QuestionType.scale || QuestionType.rating => const ScaleAnswer(4),
          QuestionType.ranking => const RankingAnswer({
            'Option 1': 2,
            'Option 2': 1,
          }),
          QuestionType.likert => const LikertAnswer({'Énoncé 1': 'Peu'}),
          QuestionType.table =>
            q.id == 'tools'
                ? TableAnswer([
                    {'Outil': 'CRM', 'Note': i % 2 == 0 ? 2 : 4},
                    {'Outil': 'Devis', 'Note': 9},
                  ])
                : const TableAnswer([
                    {'Élément': 'Formation', 'Commentaire': 'Urgent'},
                  ]),
        };
        response.setAnswer('s', q.id, answer);
      }
      return response;
    }(),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('les réponses de tous les IVs sont agrégées', () {
    final structure = _structure();
    final report = Reports.build(structure, _responses(structure));
    expect(report.respondents.length, 12);

    final tools = report.sections.single.questions.firstWhere(
      (q) => q.title == 'Satisfaction des outils',
    );
    final heatmap = tools.charts.single as ReportHeatmap;
    expect(heatmap.columns.length, 13);
    expect(heatmap.rows.first.$2.last, 3);
    expect(
      report.highlights,
      contains(
        'Satisfaction des outils : plus faibles — CRM (3/10), Devis (9/10)',
      ),
    );
  });

  test('le rapport PDF est généré', () async {
    final structure = _structure();
    final report = Reports.build(structure, _responses(structure));
    final bytes = await buildReportPdf(report, DateTime(2026, 12, 3));
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
  });

  testWidgets('les graphiques s’affichent sans erreur', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final structure = _structure();
    final report = Reports.build(structure, _responses(structure));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                for (final q in report.sections.single.questions)
                  for (final chart in q.charts) ReportChartView(chart),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Détail des saisies'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
