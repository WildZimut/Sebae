import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';

import 'package:fl_chart/fl_chart.dart';

import '../../wuect/utils/error_handler.dart';
import '../models/simplified_comparison.dart';
import '../services/wuect_easy_report_service.dart';
import '../services/wuect_easy_study_service.dart';

class WuectEasyScreen extends StatefulWidget {
  final SimplifiedComparison? study;

  const WuectEasyScreen({super.key, this.study});

  @override
  State<WuectEasyScreen> createState() => _WuectEasyScreenState();
}

class _WuectEasyScreenState extends State<WuectEasyScreen> {
  final _formKey = GlobalKey<FormState>();

  final _projectNameController = TextEditingController();
  final _systemName1Controller = TextEditingController();
  final _systemPower1Controller = TextEditingController();
  final _systemHours1Controller = TextEditingController(text: '1000');
  final _systemFlowRate1Controller = TextEditingController();
  final _systemName2Controller = TextEditingController();
  final _systemPower2Controller = TextEditingController();
  final _systemHours2Controller = TextEditingController(text: '1000');
  final _systemFlowRate2Controller = TextEditingController();
  final _price1Controller = TextEditingController(text: '0,10');
  final _price2Controller = TextEditingController(text: '0,13');
  final _price3Controller = TextEditingController(text: '0,15');

  final _numberFormat = NumberFormat('#,##0', 'fr_FR');
  final _currencyFormat = NumberFormat.currency(
    locale: 'fr_FR',
    symbol: '€',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    final study = widget.study;
    if (study != null) {
      _projectNameController.text = study.projectName;
      _systemName1Controller.text = study.systemName1;
      _systemPower1Controller.text = _formatInput(study.systemPower1);
      _systemHours1Controller.text = _formatInput(study.systemHours1);
      _systemFlowRate1Controller.text = _formatInput(study.systemFlowRate1);
      _systemName2Controller.text = study.systemName2;
      _systemPower2Controller.text = _formatInput(study.systemPower2);
      _systemHours2Controller.text = _formatInput(study.systemHours2);
      _systemFlowRate2Controller.text = _formatInput(study.systemFlowRate2);
      if (study.electricityPrices.length >= 3) {
        _price1Controller.text = _formatInput(study.electricityPrices[0]);
        _price2Controller.text = _formatInput(study.electricityPrices[1]);
        _price3Controller.text = _formatInput(study.electricityPrices[2]);
      }
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _projectNameController,
      _systemName1Controller,
      _systemPower1Controller,
      _systemHours1Controller,
      _systemFlowRate1Controller,
      _systemName2Controller,
      _systemPower2Controller,
      _systemHours2Controller,
      _systemFlowRate2Controller,
      _price1Controller,
      _price2Controller,
      _price3Controller,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String _formatInput(double value) {
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(2).replaceAll('.', ',');
  }

  double? _parseNumber(String value) {
    return double.tryParse(
      value.trim().replaceAll(',', '.').replaceAll(' ', ''),
    );
  }

  SimplifiedComparison? _buildComparison() {
    final power1 = _parseNumber(_systemPower1Controller.text);
    final hours1 = _parseNumber(_systemHours1Controller.text);
    final flowRate1 = _parseNumber(_systemFlowRate1Controller.text);
    final power2 = _parseNumber(_systemPower2Controller.text);
    final hours2 = _parseNumber(_systemHours2Controller.text);
    final flowRate2 = _parseNumber(_systemFlowRate2Controller.text);
    final price1 = _parseNumber(_price1Controller.text);
    final price2 = _parseNumber(_price2Controller.text);
    final price3 = _parseNumber(_price3Controller.text);

    if (power1 == null ||
        hours1 == null ||
        flowRate1 == null ||
        power2 == null ||
        hours2 == null ||
        flowRate2 == null ||
        price1 == null ||
        price2 == null ||
        price3 == null) {
      return null;
    }

    return SimplifiedComparison(
      id: widget.study?.id,
      createdAt: widget.study?.createdAt,
      projectName: _projectNameController.text,
      systemName1: _systemName1Controller.text.trim(),
      systemPower1: power1,
      systemHours1: hours1,
      systemFlowRate1: flowRate1,
      systemName2: _systemName2Controller.text.trim(),
      systemPower2: power2,
      systemHours2: hours2,
      systemFlowRate2: flowRate2,
      electricityPrices: [price1, price2, price3],
    );
  }

  Future<void> _exportDocx() async {
    if (!_formKey.currentState!.validate()) return;

    final comparison = _buildComparison();
    if (comparison == null) {
      ErrorHandler.showSnackBar(
        context,
        'Veuillez vérifier les valeurs numériques.',
        error: true,
      );
      return;
    }

    try {
      Uint8List bytes;
      try {
        final template = await rootBundle.load(
          'assets/templates/WUECTeasy_template.docx',
        );
        bytes = await WuectEasyReportService.generateFromTemplate(
          templateBytes: template.buffer.asUint8List(),
          comparison: comparison,
        );
      } catch (_) {
        bytes = await WuectEasyReportService.generateDocx(comparison);
      }
      final safeProjectName = comparison.projectName.trim().replaceAll(
        RegExp(r'[^a-zA-Z0-9_-]'),
        '_',
      );
      final fileName =
          '${safeProjectName.isEmpty ? 'comparatif_energie' : safeProjectName}_simplifie.docx';

      final filePath = await FilePicker.saveFile(
        dialogTitle: 'Enregistrer le comparatif simplifié',
        fileName: fileName,
        allowedExtensions: ['docx'],
        type: FileType.custom,
        bytes: bytes,
        mimeType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      );

      if (filePath != null && mounted) {
        ErrorHandler.showSnackBar(
          context,
          'Rapport Word enregistré : $filePath',
        );
      }
    } catch (e) {
      if (mounted) {
        ErrorHandler.showSnackBar(
          context,
          'Erreur lors de l’export Word : $e',
          error: true,
        );
      }
    }
  }

  Future<void> _saveStudy() async {
    if (!_formKey.currentState!.validate()) return;

    final comparison = _buildComparison();
    if (comparison == null) {
      ErrorHandler.showSnackBar(
        context,
        'Veuillez vérifier les valeurs numériques.',
        error: true,
      );
      return;
    }

    try {
      await WuectEasyStudyService.save(comparison);
      if (mounted) {
        ErrorHandler.showSnackBar(context, 'Étude WUECTeasy enregistrée');
      }
    } catch (e) {
      if (mounted) {
        ErrorHandler.showSnackBar(
          context,
          'Erreur lors de l’enregistrement : $e',
          error: true,
        );
      }
    }
  }

  String _formatNumber(double value) {
    return _numberFormat.format(value.round()).replaceAll(',', ' ');
  }

  String _formatCurrency(double value) {
    return _currencyFormat.format(value);
  }

  Widget _numberField({
    required TextEditingController controller,
    required String label,
    required String suffix,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        suffixText: suffix,
        border: const OutlineInputBorder(),
      ),
      validator: (value) {
        final parsed = value == null ? null : _parseNumber(value);
        if (parsed == null || parsed < 0) {
          return 'Valeur numérique requise';
        }
        return null;
      },
    );
  }

  Widget _buildEnergyComparisonChart(SimplifiedComparison comparison) {
    final system1Spots = <FlSpot>[];
    final system2Spots = <FlSpot>[];

    for (var year = 1; year <= 10; year++) {
      system1Spots.add(
        FlSpot(year.toDouble(), comparison.consumptionForYears(year)),
      );
      system2Spots.add(
        FlSpot(year.toDouble(), comparison.consumption2ForYears(year)),
      );
    }

    final maxConsumption = <double>[
      ...system1Spots.map((spot) => spot.y),
      ...system2Spots.map((spot) => spot.y),
    ].reduce((first, second) => first > second ? first : second);
    final yMax = maxConsumption == 0 ? 1.0 : maxConsumption * 1.10;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Énergie consommée cumulée',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _chartLegend(
                  Theme.of(context).colorScheme.primary,
                  comparison.systemName1,
                ),
                _chartLegend(
                  Theme.of(context).colorScheme.tertiary,
                  comparison.systemName2,
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 320,
              child: LineChart(
                LineChartData(
                  minX: 1,
                  maxX: 10,
                  minY: 0,
                  maxY: yMax,
                  clipData: const FlClipData.all(),
                  gridData: const FlGridData(
                    show: true,
                    drawVerticalLine: true,
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      axisNameWidget: const Text('kWh'),
                      axisNameSize: 24,
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 68,
                        interval: yMax / 5,
                        getTitlesWidget: (value, meta) => Text(
                          _formatNumber(value),
                          style: const TextStyle(fontSize: 10),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      axisNameWidget: const Text('Années'),
                      axisNameSize: 24,
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 34,
                        interval: 1,
                        getTitlesWidget: (value, meta) {
                          final year = value.toInt();
                          if (value != year.toDouble() ||
                              year < 1 ||
                              year > 10) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              year.toString(),
                              style: const TextStyle(fontSize: 11),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: system1Spots,
                      isCurved: false,
                      color: Theme.of(context).colorScheme.primary,
                      barWidth: 3,
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        show: true,
                        checkToShowDot: (spot, barData) =>
                            spot.x == 1 || spot.x == 5 || spot.x == 10,
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        color: Theme.of(context).colorScheme.primary
                            .withValues(alpha: 0.10),
                      ),
                    ),
                    LineChartBarData(
                      spots: system2Spots,
                      isCurved: false,
                      color: Theme.of(context).colorScheme.tertiary,
                      barWidth: 3,
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        show: true,
                        checkToShowDot: (spot, barData) =>
                            spot.x == 1 || spot.x == 5 || spot.x == 10,
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        color: Theme.of(context).colorScheme.tertiary
                            .withValues(alpha: 0.10),
                      ),
                    ),
                  ],
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => Colors.black87,
                      getTooltipItems: (touchedSpots) {
                        return touchedSpots.map((spot) {
                          final label = spot.barIndex == 0
                              ? comparison.systemName1
                              : comparison.systemName2;
                          return LineTooltipItem(
                            '$label\nAnnée ${spot.x.toInt()} : ${_formatNumber(spot.y)} kWh',
                            const TextStyle(color: Colors.white),
                          );
                        }).toList();
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chartLegend(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(label),
      ],
    );
  }

  Widget _buildSpecificPowerChart(SimplifiedComparison comparison) {
    // ignore: unused_local_variable
    final spots = [
      FlSpot(1, comparison.specificPower1),
      FlSpot(2, comparison.specificPower2),
    ];
    final maxY = [comparison.specificPower1, comparison.specificPower2]
        .reduce((first, second) => first > second ? first : second);
    final yMax = maxY == 0 ? 1.0 : maxY * 1.2;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Puissance spécifique (kWh/m³)',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _chartLegend(
                  Theme.of(context).colorScheme.primary,
                  comparison.systemName1,
                ),
                _chartLegend(
                  Theme.of(context).colorScheme.tertiary,
                  comparison.systemName2,
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 320,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: yMax,
                  minY: 0,
                  barGroups: [
                    BarChartGroupData(
                      x: 1,
                      barRods: [
                        BarChartRodData(
                          toY: comparison.specificPower1,
                          color: Theme.of(context).colorScheme.primary,
                          width: 24,
                          borderRadius: BorderRadius.circular(4),
                          backDrawRodData: BackgroundBarChartRodData(
                            show: true,
                            toY: yMax,
                            color: Theme.of(context).colorScheme.primary
                                .withValues(alpha: 0.1),
                          ),
                        ),
                      ],
                      showingTooltipIndicators: [0],
                    ),
                    BarChartGroupData(
                      x: 2,
                      barRods: [
                        BarChartRodData(
                          toY: comparison.specificPower2,
                          color: Theme.of(context).colorScheme.tertiary,
                          width: 24,
                          borderRadius: BorderRadius.circular(4),
                          backDrawRodData: BackgroundBarChartRodData(
                            show: true,
                            toY: yMax,
                            color: Theme.of(context).colorScheme.tertiary
                                .withValues(alpha: 0.1),
                          ),
                        ),
                      ],
                      showingTooltipIndicators: [0],
                    ),
                  ],
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      axisNameWidget: const Text('kWh/m³'),
                      axisNameSize: 24,
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 56,
                        interval: yMax / 5,
                        getTitlesWidget: (value, meta) => Text(
                          value.toStringAsFixed(2).replaceAll('.', ','),
                          style: const TextStyle(fontSize: 10),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      axisNameSize: 24,
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 34,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index == 1) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                comparison.systemName1,
                                style: const TextStyle(fontSize: 11),
                              ),
                            );
                          } else if (index == 2) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                comparison.systemName2,
                                style: const TextStyle(fontSize: 11),
                              ),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                  ),
                  gridData: const FlGridData(
                    show: true,
                    drawVerticalLine: false,
                  ),
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => Colors.black87,
                      getTooltipItem: (
                        group,
                        groupIndex,
                        rod,
                        rodIndex,
                      ) {
                        final systemName = group.x == 1
                            ? comparison.systemName1
                            : comparison.systemName2;
                        final specificPower = group.x == 1
                            ? comparison.specificPower1
                            : comparison.specificPower2;
                        return BarTooltipItem(
                          '$systemName\n${specificPower.toStringAsFixed(2).replaceAll('.', ',')} kWh/m³',
                          const TextStyle(color: Colors.white),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _preview(SimplifiedComparison comparison) {
    final rows = [1, 5, 10].map((years) {
      final firstPrice = comparison.electricityPrices.first;
      final lastPrice = comparison.electricityPrices.last;
      return DataRow(
        cells: [
          DataCell(Text('$years an${years > 1 ? 's' : ''}')),
          DataCell(Text(_formatNumber(comparison.savingForYears(years)))),
          DataCell(
            Text(
              _formatCurrency(comparison.cumulativeSaving(years, firstPrice)),
            ),
          ),
          DataCell(
            Text(
              _formatCurrency(comparison.cumulativeSaving(years, lastPrice)),
            ),
          ),
        ],
      );
    }).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Aperçu du comparatif',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              '${comparison.systemName1} : ${_formatNumber(comparison.systemPower1)} kW - ${_formatNumber(comparison.systemFlowRate1)} m³/h',
            ),
            Text(
              '${comparison.systemName2} : ${_formatNumber(comparison.systemPower2)} kW - ${_formatNumber(comparison.systemFlowRate2)} m³/h',
            ),
            Text(
              'Économie de puissance : ${_formatNumber(comparison.systemPower1 - comparison.systemPower2)} kW (${comparison.powerReductionPercent.toStringAsFixed(1).replaceAll('.', ',')} %)',
            ),
            Text(
              'Puissance spécifique ${comparison.systemName1} : ${comparison.specificPower1.toStringAsFixed(2).replaceAll('.', ',')} kWh/m³',
            ),
            Text(
              'Puissance spécifique ${comparison.systemName2} : ${comparison.specificPower2.toStringAsFixed(2).replaceAll('.', ',')} kWh/m³',
            ),
            if (comparison.systemFlowRate1 > 0 && comparison.systemFlowRate2 > 0)
              Text(
                'Réduction puissance spécifique : ${comparison.specificPowerReductionPercent.toStringAsFixed(1).replaceAll('.', ',')} %',
              ),
            Text(
              'Gain énergétique annuel : ${_formatNumber(comparison.annualSavingConsumption)} kWh',
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Durée')),
                  DataColumn(label: Text('Économie kWh')),
                  DataColumn(label: Text('Économie prix bas')),
                  DataColumn(label: Text('Économie prix haut')),
                ],
                rows: rows,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _chartPreview(SimplifiedComparison comparison) {
    final data = [1, 5, 10].map((years) {
      final savingKwh = comparison.savingForYears(years);
      // ignore: unused_local_variable
      final savingPriceLow = comparison.cumulativeSaving(
        years,
        comparison.electricityPrices.first,
      );
      // ignore: unused_local_variable
      final savingPriceHigh = comparison.cumulativeSaving(
        years,
        comparison.electricityPrices.last,
      );
      return FlSpot(years.toDouble(), savingKwh);
    }).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Comparatif graphique',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 300,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: true),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: true),
                    ),
                  ),
                  borderData: FlBorderData(
                    show: true,
                    border: Border.all(
                      color: const Color(0xff37434d),
                      width: 1,
                    ),
                  ),
                  minX: 0,
                  maxX: 10,
                  minY: 0,
                  maxY: comparison.savingForYears(10) * 1.1,
                  lineBarsData: [
                    LineChartBarData(
                      spots: data,
                      isCurved: true,
                      color: Colors.blue,
                      dotData: FlDotData(show: false),
                      belowBarData: BarAreaData(show: false),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final comparison = _buildComparison();

    return Scaffold(
      appBar: AppBar(
        title: const Text('WUECTeasy - Comparatif simplifié'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save_outlined),
            tooltip: 'Enregistrer l’étude',
            onPressed: _saveStudy,
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        onChanged: () => setState(() {}),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _projectNameController,
                decoration: const InputDecoration(
                  labelText: 'Nom du projet',
                  prefixIcon: Icon(Icons.folder_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Veuillez saisir le nom du projet'
                    : null,
              ),
              const SizedBox(height: 16),
              Text(
                'Premier système',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _systemName1Controller,
                decoration: const InputDecoration(
                  labelText: 'Nom du système 1',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? 'Nom requis' : null,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _numberField(
                      controller: _systemPower1Controller,
                      label: 'Puissance du système 1',
                      suffix: 'kW',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _numberField(
                      controller: _systemHours1Controller,
                      label: 'Heures du système 1',
                      suffix: 'h/an',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _numberField(
                controller: _systemFlowRate1Controller,
                label: 'Débit du système 1',
                suffix: 'm³/h',
              ),
              const SizedBox(height: 16),
              Text(
                'Second système',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _systemName2Controller,
                decoration: const InputDecoration(
                  labelText: 'Nom du système 2',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                    value == null || value.trim().isEmpty ? 'Nom requis' : null,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _numberField(
                      controller: _systemPower2Controller,
                      label: 'Puissance du système 2',
                      suffix: 'kW',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _numberField(
                      controller: _systemHours2Controller,
                      label: 'Heures du système 2',
                      suffix: 'h/an',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _numberField(
                controller: _systemFlowRate2Controller,
                label: 'Débit du système 2',
                suffix: 'm³/h',
              ),
              const SizedBox(height: 16),
              Text(
                'Prix de l’électricité',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final entry in [
                    _price1Controller,
                    _price2Controller,
                    _price3Controller,
                  ].asMap().entries) ...[
                    if (entry.key > 0) const SizedBox(width: 12),
                    Expanded(
                      child: _numberField(
                        controller: entry.value,
                        label: 'Scénario ${entry.key + 1}',
                        suffix: '€/kWh',
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              if (comparison != null) _preview(comparison),
              const SizedBox(height: 16),
              if (comparison != null) _buildEnergyComparisonChart(comparison),
              const SizedBox(height: 16),
              if (comparison != null) _buildSpecificPowerChart(comparison),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _exportDocx,
                icon: const Icon(Icons.description_outlined),
                label: const Text('Exporter en Word'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _saveStudy,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Sauvegarder l’étude'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
