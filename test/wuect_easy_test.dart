import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sebae/modules/wuect_easy/models/simplified_comparison.dart';
import 'package:sebae/modules/wuect_easy/services/wuect_easy_report_service.dart';

void main() {
  test('WUECTeasy calcule les consommations et économies', () {
    const comparison = SimplifiedComparison(
      projectName: 'Comparatif test',
      systemName1: 'Système KSB',
      systemPower1: 1181,
      systemFlowRate1: 0,
      systemHours1: 663,
      systemName2: 'Système GRUNDFOS',
      systemPower2: 1032,
      systemFlowRate2: 0,
      systemHours2: 663,
      electricityPrices: [0.10, 0.13, 0.15],
    );

    expect(comparison.annualConsumption1, closeTo(783003, 0.001));
    expect(comparison.annualConsumption2, closeTo(684216, 0.001));
    expect(comparison.annualSavingConsumption, closeTo(98787, 0.001));
    expect(comparison.annualSavingAt(0.10), closeTo(9878.7, 0.001));
    expect(comparison.cumulativeSaving(5, 0.13), closeTo(64211.55, 0.001));
  });

  test('WUECTeasy génère un document DOCX exploitable', () async {
    const comparison = SimplifiedComparison(
      projectName: 'Station test',
      systemName1: 'Ancien',
      systemPower1: 100,
      systemFlowRate1: 0,
      systemHours1: 200,
      systemName2: 'Nouveau',
      systemPower2: 80,
      systemFlowRate2: 0,
      systemHours2: 200,
      electricityPrices: [0.10, 0.13, 0.15],
    );

    final bytes = await WuectEasyReportService.generateDocx(comparison);
    final archive = ZipDecoder().decodeBytes(bytes);
    final document = archive.findFile('word/document.xml');

    expect(document, isNotNull);
    final xml = utf8.decode(document!.content as List<int>);
    expect(xml, contains('Station test'));
    expect(xml, contains('Ancien'));
    expect(xml, contains('Nouveau'));
  });

  test('WUECTeasy fournit les tags du template', () {
    const comparison = SimplifiedComparison(
      projectName: 'Station test',
      systemName1: 'Ancien',
      systemPower1: 1181,
      systemFlowRate1: 0,
      systemHours1: 1000,
      systemName2: 'Nouveau',
      systemPower2: 1032,
      systemFlowRate2: 0,
      systemHours2: 1000,
      electricityPrices: [0.10, 0.13, 0.15],
    );

    final tags = WuectEasyReportService.buildTemplateTags(comparison);
    expect(tags['PROJECT_NAME'], 'Station test');
    expect(tags['SYSTEM_POWER_1'], '1 181 kW');
    expect(tags['CUMULATIVE_SAVING_10Y_PRICE_3'], '223 500 €');
  });
}
