import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sebae/modules/assessment/index.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Widget> _app(Widget Function(AssessmentTemplateService) home) async {
  final templates = AssessmentModule.createTemplateService();
  final responses = AssessmentModule.createAssessmentService(templates);
  await responses.init();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: templates),
      ChangeNotifierProvider.value(value: responses),
    ],
    child: MaterialApp(home: home(templates)),
  );
}

void _largeScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1600, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // Le cache d'assets garde un Future lié à la zone du test précédent.
    rootBundle.clear();
  });

  testWidgets('l’accueil ouvre l’éditeur et une question se déplie', (
    tester,
  ) async {
    _largeScreen(tester);
    await tester.pumpWidget(await _app((_) => const AssessmentHome()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Assessment IV - Modèle par défaut'));
    await tester.pumpAndSettle();
    expect(find.byType(FormEditorScreen), findsOneWidget);

    await tester.tap(find.textContaining('1. Sur quels équipements'));
    await tester.pumpAndSettle();
    expect(find.text('Ajouter une option'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tableau prérempli, grille Likert et question obligatoire', (
    tester,
  ) async {
    _largeScreen(tester);
    final template = AssessmentTemplate(
      name: 'T',
      structure: AssessmentStructure(
        title: 'T',
        themes: [
          FormSection(
            title: 'S',
            questions: [
              Question(
                text: 'Outils',
                type: QuestionType.table,
                columns: const [
                  TableColumn(name: 'Outil', type: QuestionType.text),
                  TableColumn(name: 'Note', type: QuestionType.scale),
                ],
                rows: const [
                  {'Outil': 'CRM'},
                  {'Outil': 'Installed Base'},
                ],
              ),
              Question.blank(QuestionType.likert),
              Question(
                text: 'Obligatoire ?',
                type: QuestionType.text,
                required: true,
              ),
            ],
          ),
        ],
      ),
    );
    await tester.pumpWidget(
      await _app((_) => FormFillScreen(template: template, preview: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text('CRM'), findsOneWidget);
    expect(find.text('Installed Base'), findsOneWidget);
    expect(find.text('Énoncé 1'), findsOneWidget);

    await tester.ensureVisible(find.text('Envoyer'));
    await tester.tap(find.text('Envoyer'));
    await tester.pumpAndSettle();
    expect(find.text('Cette question est obligatoire.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('les sections se réduisent et se réaffichent', (tester) async {
    _largeScreen(tester);
    await tester.pumpWidget(
      await _app(
        (templates) =>
            FormEditorScreen(templateId: templates.templates.first.id),
      ),
    );
    await tester.pumpAndSettle();
    final question = find.textContaining('1. Sur quels équipements');

    await tester.tap(find.text('Réduire toutes les sections'));
    await tester.pumpAndSettle();
    expect(question, findsNothing);
    expect(find.text('Ajouter une question'), findsNothing);

    await tester.tap(find.byTooltip('Afficher la section').first);
    await tester.pumpAndSettle();
    expect(question, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
