import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../models/simplified_comparison.dart';
import '../../wuect/services/word_report_service.dart';

class WuectEasyReportService {
  static Future<Uint8List> generateDocx(SimplifiedComparison comparison) async {
    final documentXml = _buildDocumentXml(comparison);

    final archive = Archive()
      ..addFile(
        ArchiveFile(
          '[Content_Types].xml',
          utf8.encode(_contentTypesXml).length,
          utf8.encode(_contentTypesXml),
        ),
      )
      ..addFile(
        ArchiveFile(
          '_rels/.rels',
          utf8.encode(_rootRelationshipsXml).length,
          utf8.encode(_rootRelationshipsXml),
        ),
      )
      ..addFile(
        ArchiveFile(
          'word/document.xml',
          utf8.encode(documentXml).length,
          utf8.encode(documentXml),
        ),
      )
      ..addFile(
        ArchiveFile(
          'word/_rels/document.xml.rels',
          utf8.encode(_documentRelationshipsXml).length,
          utf8.encode(_documentRelationshipsXml),
        ),
      )
      ..addFile(
        ArchiveFile(
          'docProps/core.xml',
          utf8.encode(_coreXml(comparison.projectName)).length,
          utf8.encode(_coreXml(comparison.projectName)),
        ),
      )
      ..addFile(
        ArchiveFile(
          'docProps/app.xml',
          utf8.encode(_appXml).length,
          utf8.encode(_appXml),
        ),
      )
      ..addFile(
        ArchiveFile(
          'word/styles.xml',
          utf8.encode(_stylesXml).length,
          utf8.encode(_stylesXml),
        ),
      );

    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  static String _buildDocumentXml(SimplifiedComparison c) {
    final projectName = c.projectName.trim().isEmpty
        ? 'Projet sans nom'
        : c.projectName.trim();
    final consumptionRows = <Map<String, String>>[
      {'name': c.systemName1, 'value': _kwh(c.annualConsumption1)},
      {'name': c.systemName2, 'value': _kwh(c.annualConsumption2)},
      {'name': 'Gain annuel', 'value': _kwh(c.annualSavingConsumption)},
    ];

    final costTable1 = _costTable(c, 1);
    final costTable5 = _costTable(c, 5);
    final costTable10 = _costTable(c, 10);

    return '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>
    ${_title(projectName)}
    ${_heading('Données d’entrée')}
    ${_paragraph('Puissance électrique ${_xml(c.systemName1)} : ${_kw(c.systemPower1)}')}
    ${_paragraph('Puissance électrique ${_xml(c.systemName2)} : ${_kw(c.systemPower2)}')}
    ${_paragraph('Écart de puissance : ${_kw(c.systemPower1 - c.systemPower2)}')}
    ${_paragraph('Temps de fonctionnement : ${_hours(c.systemHours1)} pour ${_xml(c.systemName1)}')}
    ${_paragraph('Temps de fonctionnement : ${_hours(c.systemHours2)} pour ${_xml(c.systemName2)}')}
    ${_heading('Consommation électrique')}
    ${_simpleTable(['Système', 'Consommation annuelle'], consumptionRows)}
    ${_heading('Coût énergétique annuel')}
    $costTable1
    ${_heading('Coût cumulé sur 5 ans')}
    $costTable5
    ${_heading('Coût cumulé sur 10 ans')}
    $costTable10
    ${_heading('Synthèse')}
    ${_paragraph('Le passage de ${_xml(c.systemName1)} à ${_xml(c.systemName2)} permet une réduction de puissance installée de ${c.powerReductionPercent.toStringAsFixed(1).replaceAll('.', ',')} %.')}
    ${_paragraph('Soit ${_kwh(c.annualSavingConsumption)} économisés par an.')}
    ${_paragraph('Entre ${_eur(c.cumulativeSaving(10, c.electricityPrices.first))} et ${_eur(c.cumulativeSaving(10, c.electricityPrices.last))} d’économies sur 10 ans selon le coût de l’énergie.')}
    <w:sectPr>
      <w:pgSz w:w="11906" w:h="16838"/>
      <w:pgMar w:top="850" w:right="850" w:bottom="850" w:left="850" w:header="360" w:footer="360" w:gutter="0"/>
    </w:sectPr>
  </w:body>
</w:document>''';
  }

  static String _costTable(SimplifiedComparison c, int years) {
    final rows = c.electricityPrices.map((price) {
      return {
        'name': '${price.toStringAsFixed(2).replaceAll('.', ',')} €/kWh',
        'value1': _eur(c.cumulativeCost1(years, price)),
        'value2': _eur(c.cumulativeCost2(years, price)),
        'saving': _eur(c.cumulativeSaving(years, price)),
      };
    }).toList();

    final header = [
      'Prix de l’électricité',
      c.systemName1,
      c.systemName2,
      'Économie',
    ];
    final widths = ['2400', '2400', '2400', '2400'];

    final rowsXml = rows.map((row) {
      return _tableRow([
        row['name']!,
        row['value1']!,
        row['value2']!,
        row['saving']!,
      ], false);
    }).join();

    return '''<w:tbl>
      <w:tblPr><w:tblW w:w="0" w:type="auto"/><w:tblBorders>
        <w:top w:val="single" w:sz="4" w:color="BFBFBF"/><w:left w:val="single" w:sz="4" w:color="BFBFBF"/><w:bottom w:val="single" w:sz="4" w:color="BFBFBF"/><w:right w:val="single" w:sz="4" w:color="BFBFBF"/><w:insideH w:val="single" w:sz="4" w:color="BFBFBF"/><w:insideV w:val="single" w:sz="4" w:color="BFBFBF"/>
      </w:tblBorders></w:tblPr>
      ${_grid(widths)}
      ${_tableRow(header, true)}
      $rowsXml
    </w:tbl>''';
  }

  static String _simpleTable(
    List<String> header,
    List<Map<String, String>> rows,
  ) {
    final widths = ['5600', '4000'];
    final rowsXml = rows.map((row) {
      return _tableRow([row['name']!, row['value']!], false);
    }).join();

    return '''<w:tbl>
      <w:tblPr><w:tblW w:w="0" w:type="auto"/><w:tblBorders>
        <w:top w:val="single" w:sz="4" w:color="BFBFBF"/><w:left w:val="single" w:sz="4" w:color="BFBFBF"/><w:bottom w:val="single" w:sz="4" w:color="BFBFBF"/><w:right w:val="single" w:sz="4" w:color="BFBFBF"/><w:insideH w:val="single" w:sz="4" w:color="BFBFBF"/><w:insideV w:val="single" w:sz="4" w:color="BFBFBF"/>
      </w:tblBorders></w:tblPr>
      ${_grid(widths)}
      ${_tableRow(header, true)}
      $rowsXml
    </w:tbl>''';
  }

  static String _grid(List<String> widths) {
    return '<w:tblGrid>${widths.map((w) => '<w:gridCol w:w="$w"/>').join()}</w:tblGrid>';
  }

  static String _tableRow(List<String> values, bool header) {
    final cells = values.map((value) {
      final bold = header ? '<w:b/>' : '';
      final shading = header ? '<w:shd w:fill="D9EAF7"/>' : '';
      return '<w:tc><w:tcPr>$shading</w:tcPr><w:p><w:r><w:rPr>$bold</w:rPr><w:t>${_xml(value)}</w:t></w:r></w:p></w:tc>';
    }).join();
    return '<w:tr>$cells</w:tr>';
  }

  static String _title(String text) =>
      '<w:p><w:pPr><w:jc w:val="center"/></w:pPr><w:r><w:rPr><w:b/><w:sz w:val="36"/></w:rPr><w:t>${_xml(text)}</w:t></w:r></w:p>';

  static String _heading(String text) =>
      '<w:p><w:r><w:rPr><w:b/><w:sz w:val="28"/></w:rPr><w:t>${_xml(text)}</w:t></w:r></w:p>';

  static String _paragraph(String text) =>
      '<w:p><w:r><w:t>${_xml(text)}</w:t></w:r></w:p>';

  static String _xml(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static String _kw(double value) => '${_number(value, decimals: 0)} kW';
  static String _kwh(double value) => '${_number(value, decimals: 0)} kWh';
  static String _m3h(double value) => '${_number(value, decimals: 0)} m³/h';
  static String _hours(double value) => '${_number(value, decimals: 0)} h/an';
  static String _eur(double value) => '${_number(value, decimals: 0)} €';
  static String _kwhPerM3(double value) => '${_number(value, decimals: 2)} kWh/m³';

  static String _number(double value, {int decimals = 1}) {
    if (decimals == 0) {
      return value.round().toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (match) => ' ',
      );
    }
    return value
        .toStringAsFixed(decimals)
        .replaceAll('.', ',')
        .replaceAllMapped(
          RegExp(r'(?<=\d)(?=(\d{3})+(?:,|$))'),
          (match) => ' ',
        );
  }

  static const _contentTypesXml =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/><Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/><Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/><Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/></Types>''';

  static const _rootRelationshipsXml =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/><Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/></Relationships>''';

  static const _documentRelationshipsXml =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>''';

  static String _coreXml(String title) =>
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" xmlns:dcmitype="http://purl.org/dc/dcmitype/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"><dc:title>${_xml(title)}</dc:title><dc:creator>Sebae WUECTeasy</dc:creator></cp:coreProperties>''';

  static const _appXml =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties" xmlns:vt="http://schemas.openxmlformats.org/officeDocument/2006/docPropsVTypes"><Application>Sebae WUECTeasy</Application></Properties>''';

  static const _stylesXml =
      '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:sz w:val="22"/></w:rPr></w:rPrDefault></w:docDefaults></w:styles>''';

  static Map<String, String> buildTemplateTags(SimplifiedComparison c) {
    String eur(double value) => '${_number(value, decimals: 0)} €';
    String kwh(double value) => '${_number(value, decimals: 0)} kWh';
    String price(double value) =>
        '${value.toStringAsFixed(2).replaceAll('.', ',')} €/kWh';

    final tags = <String, String>{
      'PROJECT_NAME': c.projectName,
      'SYSTEM_NAME_1': c.systemName1,
      'SYSTEM_POWER_1': _kw(c.systemPower1),
      'SYSTEM_HOUR_1': '${_number(c.systemHours1, decimals: 0)} h/an',
      'SYSTEM_FLOW_RATE_1': _m3h(c.systemFlowRate1),
      'SYSTEM_NAME_2': c.systemName2,
      'SYSTEM_POWER_2': _kw(c.systemPower2),
      'SYSTEM_HOUR_2': '${_number(c.systemHours2, decimals: 0)} h/an',
      'SYSTEM_FLOW_RATE_2': _m3h(c.systemFlowRate2),
      'POWER_DIFFERENCE': _kw(c.systemPower1 - c.systemPower2),
      'POWER_REDUCTION_PERCENT':
          '${c.powerReductionPercent.toStringAsFixed(1).replaceAll('.', ',')} %',
      'SPECIFIC_POWER_1': _kwhPerM3(c.specificPower1),
      'SPECIFIC_POWER_2': _kwhPerM3(c.specificPower2),
      'SPECIFIC_POWER_DIFFERENCE': _kwhPerM3(c.specificPowerDifference),
      'SPECIFIC_POWER_REDUCTION_PERCENT':
          '${c.specificPowerReductionPercent.toStringAsFixed(1).replaceAll('.', ',')} %',
      'ANNUAL_CONSUMPTION_1': kwh(c.annualConsumption1),
      'ANNUAL_CONSUMPTION_2': kwh(c.annualConsumption2),
      'ANNUAL_SAVING_KWH': kwh(c.annualSavingConsumption),
    };

    for (var i = 0; i < c.electricityPrices.length && i < 3; i++) {
      final priceValue = c.electricityPrices[i];
      tags['ELECTRICITY_PRICE_${i + 1}'] = price(priceValue);
      tags['ANNUAL_COST_1_PRICE_${i + 1}'] = eur(c.annualCost1At(priceValue));
      tags['ANNUAL_COST_2_PRICE_${i + 1}'] = eur(c.annualCost2At(priceValue));
      tags['ANNUAL_SAVING_PRICE_${i + 1}'] = eur(c.annualSavingAt(priceValue));

      for (final years in const [1, 5, 10]) {
        tags['CUMULATIVE_COST_1_${years}Y_PRICE_${i + 1}'] = eur(
          c.cumulativeCost1(years, priceValue),
        );
        tags['CUMULATIVE_COST_2_${years}Y_PRICE_${i + 1}'] = eur(
          c.cumulativeCost2(years, priceValue),
        );
        tags['CUMULATIVE_SAVING_${years}Y_PRICE_${i + 1}'] = eur(
          c.cumulativeSaving(years, priceValue),
        );
      }
    }

    return tags;
  }

  static Future<Uint8List> generateFromTemplate({
    required Uint8List templateBytes,
    required SimplifiedComparison comparison,
  }) {
    return WordReportService.generateReport(
      templateBytes: templateBytes,
      tags: buildTemplateTags(comparison),
    );
  }
}
