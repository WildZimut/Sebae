import 'package:flutter/material.dart';
import '../models/gantt_task.dart';

/// Vue du diagramme de GANTT
class GanttChartView extends StatefulWidget {
  final List<GanttTask> tasks;
  final bool isReadOnly;

  const GanttChartView({
    super.key,
    required this.tasks,
    this.isReadOnly = true,
  });

  @override
  State<GanttChartView> createState() => _GanttChartViewState();
}

class _GanttChartViewState extends State<GanttChartView> {
  /// Niveau de zoom (1.0 = 100%)
  double _zoomLevel = 1.0;

  /// Date de début pour l'axe (basée sur les tâches)
  late DateTime _startDate;

  /// Date de fin pour l'axe (basée sur les tâches)
  late DateTime _endDate;

  /// Largeur totale du diagramme
  double _totalWidth = 0.0;

  /// Tâche sélectionnée
  GanttTask? _selectedTask;

  @override
  void initState() {
    super.initState();
    _calculateDateRange();
  }

  /// Calcule la plage de dates à partir des tâches
  void _calculateDateRange() {
    if (widget.tasks.isEmpty) {
      _startDate = DateTime.now();
      _endDate = DateTime.now().add(const Duration(days: 30));
      return;
    }

    // Trouver la date de début la plus tôt
    _startDate = widget.tasks
        .map((t) => t.startDate ?? DateTime.now())
        .reduce((a, b) => a.isBefore(b) ? a : b);

    // Trouver la date de fin la plus tard
    _endDate = widget.tasks
        .map((t) => t.endDate ?? DateTime.now())
        .reduce((a, b) => a.isAfter(b) ? a : b);

    // Ajouter un peu de marge
    _startDate = _startDate.subtract(const Duration(days: 2));
    _endDate = _endDate.add(const Duration(days: 2));
  }

  /// Calcule la position horizontale d'une date
  double _getDatePosition(DateTime date) {
    final daysFromStart = date.difference(_startDate).inDays;

    // Largeur en pixels par jour (avec zoom)
    final pixelsPerDay = 100.0 * _zoomLevel;

    return daysFromStart * pixelsPerDay;
  }

  /// Calcule la largeur d'une tâche
  double _getTaskWidth(GanttTask task) {
    final startPos = _getDatePosition(task.startDate ?? DateTime.now());
    final endPos = _getDatePosition(task.endDate ?? DateTime.now());
    return endPos - startPos + 40; // +40 pour un minimum de largeur
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tasks.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Diagramme de GANTT'),
        ),
        body: const Center(
          child: Text('Aucune tâche à afficher'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Diagramme de GANTT'),
        actions: [
          IconButton(
            icon: const Icon(Icons.zoom_in),
            onPressed: () => setState(() => _zoomLevel = (_zoomLevel * 1.2).clamp(0.5, 3.0)),
          ),
          IconButton(
            icon: const Icon(Icons.zoom_out),
            onPressed: () => setState(() => _zoomLevel = (_zoomLevel / 1.2).clamp(0.5, 3.0)),
          ),
        ],
      ),
      body: Column(
        children: [
          // Légende
          _buildLegend(),
          const Divider(height: 1),
          
          // Diagramme
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Stack(
                children: [
                  // Axe des dates
                  _buildDateAxis(),
                  
                  // Tâches
                  Positioned(
                    top: 50,
                    left: 0,
                    child: _buildTasks(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Construit la légende
  Widget _buildLegend() {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        children: TaskStatus.values.map((status) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 16,
                height: 16,
                color: Color(status.colorValue),
              ),
              const SizedBox(width: 4),
              Text(status.name, style: const TextStyle(fontSize: 12)),
            ],
          );
        }).toList(),
      ),
    );
  }

  /// Construit l'axe des dates
  Widget _buildDateAxis() {
    final totalDays = _endDate.difference(_startDate).inDays;
    final pixelsPerDay = 100.0 * _zoomLevel;
    
    _totalWidth = (totalDays + 1) * pixelsPerDay;

    return SizedBox(
      width: _totalWidth,
      height: 40,
      child: CustomPaint(
        painter: DateAxisPainter(
          startDate: _startDate,
          endDate: _endDate,
          zoomLevel: _zoomLevel,
        ),
      ),
    );
  }

  /// Construit les tâches
  Widget _buildTasks() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widget.tasks.map((task) => _buildTaskRow(task)).toList(),
    );
  }

  /// Construit une ligne de tâche
  Widget _buildTaskRow(GanttTask task) {
    final startPos = _getDatePosition(task.startDate ?? DateTime.now());
    final width = _getTaskWidth(task);
    final isSelected = _selectedTask?.id == task.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Espace entre les tâches
        const SizedBox(height: 8),
        
        // Ligne de la tâche
        SizedBox(
          height: 30,
          child: Stack(
            children: [
              // Barre de la tâche
              Positioned(
                left: startPos,
                child: GestureDetector(
                  onTap: () => setState(() => _selectedTask = task),
                  child: Container(
                    width: width,
                    height: 30,
                    decoration: BoxDecoration(
                      color: Color(task.status?.colorValue ?? 0),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: isSelected ? Colors.black : Colors.transparent,
                        width: 2,
                      ),
                      boxShadow: isSelected 
                          ? [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: Center(
                      child: Text(
                        task.name ?? '',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ),
              
              // Indicateur de pourcentage
              if (task.status != TaskStatus.notStarted && 
                  task.status != TaskStatus.cancelled) ...[
                Positioned(
                  left: startPos + width - 40,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Center(
                      child: Text(
                        '${task.completionPercentage}%',
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Peintre pour l'axe des dates
class DateAxisPainter extends CustomPainter {
  final DateTime startDate;
  final DateTime endDate;
  final double zoomLevel;

  DateAxisPainter({
    required this.startDate,
    required this.endDate,
    this.zoomLevel = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final totalDays = endDate.difference(startDate).inDays;
    final pixelsPerDay = 100.0 * zoomLevel;

    // Dessiner les lignes verticales
    final paint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1.0;

    for (int day = 0; day <= totalDays; day++) {
      final x = day * pixelsPerDay;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    // Dessiner les labels de date
    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    );

    // Afficher les dates tous les 7 jours ou selon le zoom
    final interval = (zoomLevel < 1.0) ? 14 : (zoomLevel < 1.5) ? 7 : 3;

    for (int day = 0; day <= totalDays; day += interval) {
      final date = startDate.add(Duration(days: day));
      final x = day * pixelsPerDay;
      
      textPainter.text = TextSpan(
        text: '${date.day}/${date.month}',
        style: const TextStyle(fontSize: 10, color: Colors.grey),
      );
      textPainter.layout();
      
      textPainter.paint(
        canvas,
        Offset(x - textPainter.width / 2, size.height - 20),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
