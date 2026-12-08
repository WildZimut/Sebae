import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/gantt_checks.dart';
import '../models/gantt_task.dart';
import 'gantt_task_dialog.dart' show formatGanttDate;

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Plage de dates affichée par le diagramme.
class GanttRange {
  final DateTime start;
  final DateTime end;
  const GanttRange(this.start, this.end);

  /// Nombre de jours affichés (bornes incluses)
  int get days => end.difference(start).inDays + 1;

  /// Calcule la plage à partir des tâches datées (marge de 2 jours).
  /// Sans tâche datée : 30 jours à partir d'aujourd'hui.
  factory GanttRange.fromTasks(List<GanttTask> tasks, {DateTime? now}) {
    final today = _day(now ?? DateTime.now());
    DateTime? min;
    DateTime? max;
    for (final t in tasks) {
      final s = t.startDate == null ? null : _day(t.startDate!);
      final e = t.endDate == null ? null : _day(t.endDate!);
      final lo = s ?? e;
      final hi = e ?? s;
      if (lo == null || hi == null) continue;
      final a = lo.isBefore(hi) ? lo : hi;
      final b = lo.isBefore(hi) ? hi : lo;
      if (min == null || a.isBefore(min)) min = a;
      if (max == null || b.isAfter(max)) max = b;
    }
    if (min == null || max == null) {
      return GanttRange(today, today.add(const Duration(days: 30)));
    }
    return GanttRange(
      min.subtract(const Duration(days: 2)),
      max.add(const Duration(days: 2)),
    );
  }
}

/// Vue du diagramme de GANTT
class GanttChartView extends StatefulWidget {
  final List<GanttTask> tasks;
  final bool isReadOnly;

  /// Appelé quand une barre est déplacée à la souris (mode édition seulement)
  final ValueChanged<List<GanttTask>>? onTasksChanged;

  const GanttChartView({
    super.key,
    required this.tasks,
    this.isReadOnly = true,
    this.onTasksChanged,
  });

  @override
  State<GanttChartView> createState() => _GanttChartViewState();
}

class _GanttChartViewState extends State<GanttChartView> {
  static const double _rowHeight = 36;
  static const double _axisHeight = 34;
  static const double _nameWidth = 170;

  double _zoomLevel = 1.0;
  late GanttRange _range;
  String? _selectedId;
  late List<GanttTask> _tasks;

  /// Décalage (en pixels) de la barre en cours de déplacement
  String? _dragId;
  double _dragDx = 0;

  bool get _editable => !widget.isReadOnly && widget.onTasksChanged != null;

  @override
  void initState() {
    super.initState();
    _tasks = List<GanttTask>.from(widget.tasks);
    _range = GanttRange.fromTasks(_tasks);
  }

  @override
  void didUpdateWidget(covariant GanttChartView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _tasks = List<GanttTask>.from(widget.tasks);
    _range = GanttRange.fromTasks(_tasks);
  }

  bool _isDated(GanttTask t) => t.startDate != null || t.endDate != null;

  DateTime _startOf(GanttTask t) => _day(t.startDate ?? t.endDate!);
  DateTime _endOf(GanttTask t) => _day(t.endDate ?? t.startDate!);

  @override
  Widget build(BuildContext context) {
    final tasks = _tasks;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Diagramme de GANTT'),
        actions: [
          IconButton(
            tooltip: 'Zoom arrière',
            icon: const Icon(Icons.zoom_out),
            onPressed: () => setState(
              () => _zoomLevel = (_zoomLevel / 1.25).clamp(0.5, 6.0),
            ),
          ),
          IconButton(
            tooltip: 'Ajuster à la fenêtre',
            icon: const Icon(Icons.fit_screen),
            onPressed: () => setState(() => _zoomLevel = 1.0),
          ),
          IconButton(
            tooltip: 'Zoom avant',
            icon: const Icon(Icons.zoom_in),
            onPressed: () => setState(
              () => _zoomLevel = (_zoomLevel * 1.25).clamp(0.5, 6.0),
            ),
          ),
        ],
      ),
      body: tasks.isEmpty
          ? const Center(child: Text('Aucune tâche à afficher'))
          : Column(
              children: [
                _buildLegend(),
                _buildIssues(),
                const Divider(height: 1),
                Expanded(child: LayoutBuilder(builder: _buildChart)),
                if (_selectedId != null) _buildDetails(),
              ],
            ),
    );
  }

  Widget _buildChart(BuildContext context, BoxConstraints constraints) {
    final tasks = _tasks;
    final available = math.max(200.0, constraints.maxWidth - _nameWidth);
    final fitPpd = math.max(6.0, available / _range.days);
    final ppd = fitPpd * _zoomLevel;
    final chartWidth = math.max(available, _range.days * ppd);
    final chartHeight = _axisHeight + tasks.length * _rowHeight;

    double xOf(DateTime d) => d.difference(_range.start).inDays * ppd;

    // Positions des barres pour les flèches de dépendance
    final index = <String, int>{};
    for (var i = 0; i < tasks.length; i++) {
      final id = tasks[i].id;
      if (id != null) index[id] = i;
    }
    final arrows = <_Arrow>[];
    for (var i = 0; i < tasks.length; i++) {
      final t = tasks[i];
      if (!_isDated(t)) continue;
      for (final depId in t.dependencies ?? const <String>[]) {
        final j = index[depId];
        if (j == null || !_isDated(tasks[j])) continue;
        final from = tasks[j];
        arrows.add(_Arrow(
          fromX: xOf(_endOf(from)) + ppd,
          fromY: _axisHeight + j * _rowHeight + _rowHeight / 2,
          toX: xOf(_startOf(t)),
          toY: _axisHeight + i * _rowHeight + _rowHeight / 2,
        ));
      }
    }

    final names = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: _axisHeight),
        for (final t in tasks)
          SizedBox(
            height: _rowHeight,
            width: _nameWidth,
            child: InkWell(
              onTap: () => setState(() => _selectedId = t.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    t.name ?? '(sans nom)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          t.id == _selectedId ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    final chart = SizedBox(
      width: chartWidth,
      height: chartHeight,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: GanttGridPainter(
                start: _range.start,
                days: _range.days,
                pixelsPerDay: ppd,
                axisHeight: _axisHeight,
                rowHeight: _rowHeight,
                rows: tasks.length,
                today: _day(DateTime.now()),
                arrows: arrows,
              ),
            ),
          ),
          for (var i = 0; i < tasks.length; i++)
            if (_isDated(tasks[i])) _buildBar(tasks[i], i, ppd, xOf),
        ],
      ),
    );

    return SingleChildScrollView(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          names,
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: chart,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBar(
    GanttTask t,
    int row,
    double ppd,
    double Function(DateTime) xOf,
  ) {
    final top = _axisHeight + row * _rowHeight + 6;
    final left = xOf(_startOf(t)) + (_dragId != null && _dragId == t.id ? _dragDx : 0.0);
    final selected = t.id != null && t.id == _selectedId;
    final base = Color(t.status?.colorValue ?? 0xFF9E9E9E);
    final progress = ((t.completionPercentage ?? 0).clamp(0, 100)) / 100.0;

    if (t.isMilestone == true) {
      return Positioned(
        left: left + ppd / 2 - 11,
        top: top,
        child: GestureDetector(
          onHorizontalDragStart: _editable
              ? (_) => setState(() {
                  _dragId = t.id;
                  _dragDx = 0;
                })
              : null,
          onHorizontalDragUpdate: _editable
              ? (d) => setState(() => _dragDx += d.delta.dx)
              : null,
          onHorizontalDragEnd: _editable ? (_) => _finishDrag(t, ppd) : null,
          onHorizontalDragCancel: _editable
              ? () => setState(() {
                  _dragId = null;
                  _dragDx = 0;
                })
              : null,
          onTap: () => setState(() => _selectedId = t.id),
          child: Tooltip(
            message: '${t.name ?? ''} — ${formatGanttDate(t.startDate)}',
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: base,
                  border: Border.all(
                    color: selected ? Colors.black : Colors.white,
                    width: 2,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final width = math.max(8.0, (_endOf(t).difference(_startOf(t)).inDays + 1) * ppd);
    return Positioned(
      left: left,
      top: top,
      child: GestureDetector(
        onHorizontalDragStart: _editable
            ? (_) => setState(() {
                _dragId = t.id;
                _dragDx = 0;
              })
            : null,
        onHorizontalDragUpdate: _editable
            ? (d) => setState(() => _dragDx += d.delta.dx)
            : null,
        onHorizontalDragEnd: _editable ? (_) => _finishDrag(t, ppd) : null,
        onHorizontalDragCancel: _editable
            ? () => setState(() {
                _dragId = null;
                _dragDx = 0;
              })
            : null,
        onTap: () => setState(() => _selectedId = t.id),
        child: Tooltip(
          message:
              '${t.name ?? ''}\n${formatGanttDate(t.startDate)} → ${formatGanttDate(t.endDate)} · ${t.completionPercentage ?? 0} %',
          child: Container(
            width: width,
            height: _rowHeight - 12,
            decoration: BoxDecoration(
              color: base.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: selected ? Colors.black : base,
                width: selected ? 2 : 1,
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: progress,
                      heightFactor: 1,
                      child: Container(
                        decoration: BoxDecoration(
                          color: base,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
                if (width > 60)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '${t.completionPercentage ?? 0} %',
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Termine le déplacement d'une barre : décale les dates (au jour près)
  void _finishDrag(GanttTask t, double ppd) {
    final days = (_dragDx / ppd).round();
    setState(() {
      _dragId = null;
      _dragDx = 0;
      if (days == 0) return;
      final shift = Duration(days: days);
      final updated = t.copyWith(
        startDate: t.startDate?.add(shift),
        endDate: t.endDate?.add(shift),
      );
      final i = _tasks.indexWhere((x) => x.id == t.id);
      if (i >= 0) _tasks[i] = updated;
      _range = GanttRange.fromTasks(_tasks);
    });
    widget.onTasksChanged?.call(List<GanttTask>.from(_tasks));
  }

  Widget _buildDetails() {
    GanttTask? t;
    for (final x in _tasks) {
      if (x.id == _selectedId) t = x;
    }
    if (t == null) return const SizedBox.shrink();
    final dated = _isDated(t);
    return Container(
      width: double.infinity,
      color: Colors.grey.shade100,
      padding: const EdgeInsets.all(12),
      child: Text(
        '${t.name ?? ''} — ${t.status == null ? '' : TaskStatusExtension(t.status!).name} · ${t.completionPercentage ?? 0} %'
        '${dated ? ' · ${formatGanttDate(t.startDate)} → ${formatGanttDate(t.endDate)}' : ' · non planifiée'}'
        '${(t.assignee ?? '').isNotEmpty ? ' · ${t.assignee}' : ''}',
        style: const TextStyle(fontSize: 12),
      ),
    );
  }

  Widget _buildIssues() {
    final issues = ganttIssues(_tasks);
    if (issues.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: Colors.orange.shade50,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final i in issues)
            Row(
              children: [
                const Icon(Icons.warning_amber, size: 14, color: Colors.orange),
                const SizedBox(width: 6),
                Expanded(child: Text(i, style: const TextStyle(fontSize: 12))),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildLegend() {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        children: [
          for (final status in TaskStatus.values)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 14, height: 14, color: Color(status.colorValue)),
                const SizedBox(width: 4),
                Text(TaskStatusExtension(status).name, style: const TextStyle(fontSize: 12)),
              ],
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 2, height: 14, color: Colors.red),
              const SizedBox(width: 4),
              const Text("Aujourd'hui", style: TextStyle(fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Flèche de dépendance (coordonnées dans le repère du diagramme)
class _Arrow {
  final double fromX;
  final double fromY;
  final double toX;
  final double toY;
  const _Arrow({
    required this.fromX,
    required this.fromY,
    required this.toX,
    required this.toY,
  });
}

/// Peintre de l'axe des dates, de la grille, de la ligne « aujourd'hui »
/// et des flèches de dépendance.
class GanttGridPainter extends CustomPainter {
  final DateTime start;
  final int days;
  final double pixelsPerDay;
  final double axisHeight;
  final double rowHeight;
  final int rows;
  final DateTime today;
  final List<_Arrow> arrows;

  GanttGridPainter({
    required this.start,
    required this.days,
    required this.pixelsPerDay,
    required this.axisHeight,
    required this.rowHeight,
    required this.rows,
    required this.today,
    required this.arrows,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bottom = axisHeight + rows * rowHeight;
    final light = Paint()
      ..color = Colors.grey.shade200
      ..strokeWidth = 1;
    final strong = Paint()
      ..color = Colors.grey.shade400
      ..strokeWidth = 1;

    // Pas des libellés selon l'échelle
    final minLabelPx = 48.0;
    final steps = [1, 2, 7, 14, 30, 90];
    var interval = steps.last;
    for (final s in steps) {
      if (s * pixelsPerDay >= minLabelPx) {
        interval = s;
        break;
      }
    }

    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (var d = 0; d <= days; d++) {
      final date = start.add(Duration(days: d));
      final x = d * pixelsPerDay;
      final isMonthStart = date.day == 1;
      if (pixelsPerDay >= 10 || d % interval == 0 || isMonthStart) {
        canvas.drawLine(
          Offset(x, axisHeight),
          Offset(x, bottom),
          isMonthStart ? strong : light,
        );
      }
      if (d % interval == 0) {
        tp.text = TextSpan(
          text: '${date.day}/${date.month}',
          style: const TextStyle(fontSize: 10, color: Colors.black54),
        );
        tp.layout();
        tp.paint(canvas, Offset(x + 2, axisHeight - 18));
      }
    }

    // Lignes de séparation des rangées
    for (var r = 0; r <= rows; r++) {
      final y = axisHeight + r * rowHeight;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), light);
    }
    canvas.drawLine(Offset(0, axisHeight), Offset(size.width, axisHeight), strong);

    // Flèches de dépendance
    final arrowPaint = Paint()
      ..color = Colors.blueGrey
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    for (final a in arrows) {
      final midX = a.fromX + 8;
      final path = Path()..moveTo(a.fromX, a.fromY);
      if (a.toX >= midX + 4) {
        path
          ..lineTo(midX, a.fromY)
          ..lineTo(midX, a.toY)
          ..lineTo(a.toX, a.toY);
      } else {
        // la cible commence avant la fin de la source : contournement
        final midY = (a.fromY + a.toY) / 2;
        path
          ..lineTo(midX, a.fromY)
          ..lineTo(midX, midY)
          ..lineTo(a.toX - 8, midY)
          ..lineTo(a.toX - 8, a.toY)
          ..lineTo(a.toX, a.toY);
      }
      canvas.drawPath(path, arrowPaint);
      final head = Path()
        ..moveTo(a.toX, a.toY)
        ..lineTo(a.toX - 6, a.toY - 4)
        ..lineTo(a.toX - 6, a.toY + 4)
        ..close();
      canvas.drawPath(
        head,
        Paint()
          ..color = Colors.blueGrey
          ..style = PaintingStyle.fill,
      );
    }

    // Ligne « aujourd'hui »
    final offset = today.difference(start).inDays;
    if (offset >= 0 && offset <= days) {
      final x = offset * pixelsPerDay + pixelsPerDay / 2;
      canvas.drawLine(
        Offset(x, axisHeight - 6),
        Offset(x, bottom),
        Paint()
          ..color = Colors.red
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant GanttGridPainter old) =>
      old.start != start ||
      old.days != days ||
      old.pixelsPerDay != pixelsPerDay ||
      old.rows != rows ||
      old.today != today ||
      old.arrows.length != arrows.length ||
      !_sameArrows(old.arrows);

  bool _sameArrows(List<_Arrow> other) {
    for (var i = 0; i < arrows.length; i++) {
      final a = arrows[i];
      final b = other[i];
      if (a.fromX != b.fromX ||
          a.fromY != b.fromY ||
          a.toX != b.toX ||
          a.toY != b.toY) {
        return false;
      }
    }
    return true;
  }
}
