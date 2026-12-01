import 'package:hive/hive.dart';

import '../../../core/storage/box_names.dart';
import '../models/simplified_comparison.dart';

class WuectEasyStudyService {
  const WuectEasyStudyService._();

  static Box get _box => Hive.box(BoxNames.wuectEasyStudies);

  static List<SimplifiedComparison> getAll() {
    return _box.values
        .whereType<Map>()
        .map(SimplifiedComparison.fromMap)
        .toList()
      ..sort((a, b) {
        final aDate =
            a.updatedAt ??
            a.createdAt ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final bDate =
            b.updatedAt ??
            b.createdAt ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });
  }

  static Future<SimplifiedComparison> save(SimplifiedComparison study) async {
    final now = DateTime.now();
    final id = study.id ?? '${now.microsecondsSinceEpoch}';
    final saved = study.copyWith(
      id: id,
      createdAt: study.createdAt ?? now,
      updatedAt: now,
    );
    await _box.put(id, saved.toMap());
    return saved;
  }

  static Future<void> delete(String id) => _box.delete(id);
}
