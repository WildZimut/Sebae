class SimplifiedComparison {
  final String? id;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String projectName;
  final String systemName1;
  final double systemPower1;
  final double systemHours1;
  final double systemFlowRate1;
  final String systemName2;
  final double systemPower2;
  final double systemHours2;
  final double systemFlowRate2;
  final List<double> electricityPrices;

  const SimplifiedComparison({
    this.id,
    this.createdAt,
    this.updatedAt,
    required this.projectName,
    required this.systemName1,
    required this.systemPower1,
    required this.systemHours1,
    required this.systemFlowRate1,
    required this.systemName2,
    required this.systemPower2,
    required this.systemHours2,
    required this.systemFlowRate2,
    required this.electricityPrices,
  });

  double get annualConsumption1 => systemPower1 * systemHours1;
  double get annualConsumption2 => systemPower2 * systemHours2;
  double get annualSavingConsumption =>
      (annualConsumption1 - annualConsumption2).clamp(0.0, double.infinity);

  double get powerReductionPercent => systemPower1 == 0
      ? 0.0
      : ((systemPower1 - systemPower2) / systemPower1 * 100).clamp(
          0.0,
          double.infinity,
        );

  double get specificPower1 => systemFlowRate1 == 0
      ? 0.0
      : systemPower1 / systemFlowRate1;

  double get specificPower2 => systemFlowRate2 == 0
      ? 0.0
      : systemPower2 / systemFlowRate2;

  double get specificPowerDifference => specificPower1 - specificPower2;

  double get specificPowerReductionPercent => specificPower1 == 0
      ? 0.0
      : ((specificPower1 - specificPower2) / specificPower1 * 100).clamp(
          0.0,
          double.infinity,
        );

  double consumptionForYears(int years) => annualConsumption1 * years;

  double consumption2ForYears(int years) => annualConsumption2 * years;

  double savingForYears(int years) => annualSavingConsumption * years;

  double annualCost1At(double price) => annualConsumption1 * price;

  double annualCost2At(double price) => annualConsumption2 * price;

  double annualSavingAt(double price) => annualSavingConsumption * price;

  double cumulativeCost1(int years, double price) =>
      annualCost1At(price) * years;

  double cumulativeCost2(int years, double price) =>
      annualCost2At(price) * years;

  double cumulativeSaving(int years, double price) =>
      annualSavingAt(price) * years;

  Map<String, dynamic> toMap() => {
    'id': id,
    'createdAt': createdAt?.toIso8601String(),
    'updatedAt': updatedAt?.toIso8601String(),
    'projectName': projectName,
    'systemName1': systemName1,
    'systemPower1': systemPower1,
    'systemHours1': systemHours1,
    'systemFlowRate1': systemFlowRate1,
    'systemName2': systemName2,
    'systemPower2': systemPower2,
    'systemHours2': systemHours2,
    'systemFlowRate2': systemFlowRate2,
    'electricityPrices': electricityPrices,
  };

  factory SimplifiedComparison.fromMap(Map<dynamic, dynamic> map) {
    final rawPrices = map['electricityPrices'];
    final prices = rawPrices is List
        ? rawPrices.whereType<num>().map((value) => value.toDouble()).toList()
        : const <double>[0.10, 0.13, 0.15];

    return SimplifiedComparison(
      id: map['id'] as String?,
      createdAt: map['createdAt'] == null
          ? null
          : DateTime.tryParse(map['createdAt'].toString()),
      updatedAt: map['updatedAt'] == null
          ? null
          : DateTime.tryParse(map['updatedAt'].toString()),
      projectName: (map['projectName'] ?? '').toString(),
      systemName1: (map['systemName1'] ?? '').toString(),
      systemPower1: (map['systemPower1'] as num?)?.toDouble() ?? 0,
      systemHours1: (map['systemHours1'] as num?)?.toDouble() ?? 1000,
      systemFlowRate1: (map['systemFlowRate1'] as num?)?.toDouble() ?? 0,
      systemName2: (map['systemName2'] ?? '').toString(),
      systemPower2: (map['systemPower2'] as num?)?.toDouble() ?? 0,
      systemHours2: (map['systemHours2'] as num?)?.toDouble() ?? 1000,
      systemFlowRate2: (map['systemFlowRate2'] as num?)?.toDouble() ?? 0,
      electricityPrices: prices.length >= 3 ? prices : const [0.10, 0.13, 0.15],
    );
  }

  SimplifiedComparison copyWith({
    Object? id = _sentinel,
    Object? createdAt = _sentinel,
    Object? updatedAt = _sentinel,
    Object? projectName = _sentinel,
    Object? systemName1 = _sentinel,
    Object? systemPower1 = _sentinel,
    Object? systemHours1 = _sentinel,
    Object? systemFlowRate1 = _sentinel,
    Object? systemName2 = _sentinel,
    Object? systemPower2 = _sentinel,
    Object? systemHours2 = _sentinel,
    Object? systemFlowRate2 = _sentinel,
    Object? electricityPrices = _sentinel,
  }) {
    return SimplifiedComparison(
      id: id == _sentinel ? this.id : id as String?,
      createdAt: createdAt == _sentinel
          ? this.createdAt
          : createdAt as DateTime?,
      updatedAt: updatedAt == _sentinel
          ? this.updatedAt
          : updatedAt as DateTime?,
      projectName: projectName == _sentinel
          ? this.projectName
          : projectName as String,
      systemName1: systemName1 == _sentinel
          ? this.systemName1
          : systemName1 as String,
      systemPower1: systemPower1 == _sentinel
          ? this.systemPower1
          : systemPower1 as double,
      systemHours1: systemHours1 == _sentinel
          ? this.systemHours1
          : systemHours1 as double,
      systemFlowRate1: systemFlowRate1 == _sentinel
          ? this.systemFlowRate1
          : systemFlowRate1 as double,
      systemName2: systemName2 == _sentinel
          ? this.systemName2
          : systemName2 as String,
      systemPower2: systemPower2 == _sentinel
          ? this.systemPower2
          : systemPower2 as double,
      systemHours2: systemHours2 == _sentinel
          ? this.systemHours2
          : systemHours2 as double,
      systemFlowRate2: systemFlowRate2 == _sentinel
          ? this.systemFlowRate2
          : systemFlowRate2 as double,
      electricityPrices: electricityPrices == _sentinel
          ? this.electricityPrices
          : electricityPrices as List<double>,
    );
  }
}

const Object _sentinel = Object();
