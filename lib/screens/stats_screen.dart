import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final User? _user = FirebaseAuth.instance.currentUser;

  int _selectedTimeFrame = 0; // 0: Semana, 1: Mes, 2: Año
  List<Map<String, dynamic>> _moodData = [];
  Map<String, dynamic> _stats = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStatsData();
  }

  Future<void> _loadStatsData() async {
    if (_user == null) {
      setState(() => _isLoading = false);
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Obtener evaluaciones del usuario
      final evaluationsSnapshot = await _firestore
          .collection('users')
          .doc(_user!.uid)
          .collection('evaluations')
          .orderBy('createdAt', descending: true)
          .limit(30)
          .get();

      // Obtener notas del usuario
      final notesSnapshot = await _firestore
          .collection('users')
          .doc(_user!.uid)
          .collection('notes')
          .orderBy('createdAt', descending: true)
          .limit(100)
          .get();

      // Procesar datos
      _processEvaluationsData(evaluationsSnapshot.docs);
      _processNotesData(notesSnapshot.docs);
    } catch (e) {
      print('Error cargando estadísticas: $e');
      _setDefaultData();
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _processEvaluationsData(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> evaluations) {
    if (evaluations.isEmpty) {
      _setDefaultData();
      return;
    }

    // Mapeo de estados de ánimo a valores numéricos
    final moodValues = {
      'muy_bajo': 1,
      'bajo': 2,
      'moderado': 3,
      'alto': 4,
      'muy_alto': 5,
    };

    // Obtener la semana actual (Lunes a Domingo)
    final weekDays = _getCurrentWeekDays();

    // Procesar datos para el gráfico (semana actual)
    _moodData = [];

    for (int i = 0; i < weekDays.length; i++) {
      final dayData = weekDays[i];
      final dayDate = dayData['date'] as DateTime;
      final dayName = dayData['dayName'] as String;
      final dayNumber = dayData['dayNumber'] as String;

      // Buscar evaluación para este día
      QueryDocumentSnapshot<Map<String, dynamic>>? evaluationForDay;
      for (final eval in evaluations) {
        final evalData = eval.data();
        final evalDate = evalData['createdAt'] as Timestamp?;
        if (evalDate == null) continue;

        final evalDateTime = evalDate.toDate();
        if (evalDateTime.year == dayDate.year &&
            evalDateTime.month == dayDate.month &&
            evalDateTime.day == dayDate.day) {
          evaluationForDay = eval;
          break;
        }
      }

      double moodValue = 3.0;
      bool hasData = false;

      if (evaluationForDay != null) {
        final data = evaluationForDay.data();
        final mood = data['detectedMood'] ?? 'moderado';
        moodValue = (moodValues[mood] ?? 3).toDouble();
        hasData = true;
      }

      _moodData.add({
        'day': dayName,
        'dayNumber': dayNumber,
        'date': dayDate,
        'mood': moodValue,
        'color': _getMoodColor(moodValue.toInt()),
        'hasData': hasData,
      });
    }

    // Calcular estadísticas
    final allMoods = <double>[];
    for (final eval in evaluations) {
      final data = eval.data();
      final mood = data['detectedMood'] ?? 'moderado';
      allMoods.add((moodValues[mood] ?? 3).toDouble());
    }

    final averageMood = allMoods.isNotEmpty
        ? (allMoods.reduce((a, b) => a + b) / allMoods.length)
        : 3.0;

    // Calcular días consecutivos de evaluación
    int consecutiveDays = _calculateConsecutiveDays(evaluations);

    _stats = {
      'consecutiveDays': consecutiveDays,
      'averageMood': averageMood.toStringAsFixed(1),
      'totalEvaluaciones': evaluations.length,
      'totalNotes': 0,
      'lastEvaluation': evaluations.isNotEmpty
          ? (evaluations.first.data()['detectedMood'] ?? 'moderado')
          : 'moderado',
    };
  }

  List<Map<String, dynamic>> _getCurrentWeekDays() {
    final now = DateTime.now();
    final currentWeekDay = now.weekday; // 1 (Lunes) - 7 (Domingo)

    // Encontrar el lunes de esta semana
    final monday = now.subtract(Duration(days: currentWeekDay - 1));

    List<Map<String, dynamic>> weekDays = [];
    final dayNames = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

    for (int i = 0; i < 7; i++) {
      final date = monday.add(Duration(days: i));
      weekDays.add({
        'date': date,
        'dayName': dayNames[i],
        'dayNumber': DateFormat('d').format(date),
      });
    }

    return weekDays;
  }

  void _processNotesData(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> notes) {
    final notesCount = notes.length;
    setState(() {
      _stats['totalNotes'] = notesCount;
    });
  }

  int _calculateConsecutiveDays(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> evaluations) {
    if (evaluations.isEmpty) return 0;

    int consecutive = 0;
    final now = DateTime.now();
    var currentDate = DateTime(now.year, now.month, now.day);

    // Ordenar evaluaciones por fecha (más reciente primero)
    evaluations.sort((a, b) {
      final aData = a.data();
      final bData = b.data();
      final aDate =
          (aData['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
      final bDate =
          (bData['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
      return bDate.compareTo(aDate);
    });

    for (final eval in evaluations) {
      final evalData = eval.data();
      final evalDate = (evalData['createdAt'] as Timestamp?)?.toDate();
      if (evalDate == null) continue;

      final evalDay = DateTime(evalDate.year, evalDate.month, evalDate.day);

      if (evalDay.isAtSameMomentAs(currentDate) ||
          evalDay.isAtSameMomentAs(
              currentDate.subtract(const Duration(days: 1)))) {
        consecutive++;
        currentDate = evalDay;
      } else {
        break;
      }
    }

    return consecutive;
  }

  void _setDefaultData() {
    final weekDays = _getCurrentWeekDays();

    _moodData = weekDays.map((day) {
      return {
        'day': day['dayName'] as String,
        'dayNumber': day['dayNumber'] as String,
        'date': day['date'] as DateTime,
        'mood': 3.0,
        'color': Colors.amber,
        'hasData': false,
      };
    }).toList();

    _stats = {
      'consecutiveDays': 0,
      'averageMood': '3.0',
      'totalEvaluaciones': 0,
      'totalNotes': 0,
      'lastEvaluation': 'Sin datos',
    };
  }

  Color _getMoodColor(int moodValue) {
    switch (moodValue) {
      case 1:
        return Colors.red;
      case 2:
        return Colors.orange;
      case 3:
        return Colors.amber;
      case 4:
        return Colors.lightGreen;
      case 5:
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  List<Map<String, dynamic>> _getInsights() {
    final lastMood = _stats['lastEvaluation'] ?? 'moderado';
    final avgMood = double.tryParse(_stats['averageMood'] ?? '3.0') ?? 3.0;
    final consecutiveDays = _stats['consecutiveDays'] ?? 0;

    List<Map<String, dynamic>> insights = [];

    // Insight basado en el estado actual
    if (lastMood == 'muy_bajo' || lastMood == 'bajo') {
      insights.add({
        'icon': Icons.self_improvement,
        'title': 'Cuidado Emocional',
        'description':
            'Tu estado actual sugiere que podrías beneficiarte de técnicas de relajación y autocuidado.',
        'color': Colors.blue,
      });
    } else if (lastMood == 'muy_alto' || lastMood == 'alto') {
      insights.add({
        'icon': Icons.emoji_emotions,
        'title': '¡Excelente Estado!',
        'description':
            'Mantén tus hábitos positivos y comparte tu energía con los demás.',
        'color': Colors.green,
      });
    }

    // Insight basado en consistencia
    if (consecutiveDays >= 7) {
      insights.add({
        'icon': Icons.trending_up,
        'title': 'Consistencia Notable',
        'description':
            'Llevas $consecutiveDays días evaluando tu estado. ¡Sigue así!',
        'color': Colors.purple,
      });
    } else if (consecutiveDays >= 3) {
      insights.add({
        'icon': Icons.auto_awesome,
        'title': 'Buen Comienzo',
        'description':
            'Llevas $consecutiveDays días seguidos. ¡Continúa con el hábito!',
        'color': Colors.orange,
      });
    }

    // Insight basado en promedio
    if (avgMood >= 4.0) {
      insights.add({
        'icon': Icons.psychology,
        'title': 'Bienestar Sólido',
        'description':
            'Tu promedio de ${avgMood.toStringAsFixed(1)} indica un buen equilibrio emocional.',
        'color': Colors.green,
      });
    } else if (avgMood <= 2.5) {
      insights.add({
        'icon': Icons.health_and_safety,
        'title': 'Atención Recomendada',
        'description':
            'Considera practicar más actividades que mejoren tu estado de ánimo.',
        'color': Colors.orange,
      });
    }

    // Insight por defecto si no hay suficientes
    if (insights.isEmpty) {
      insights.add({
        'icon': Icons.auto_awesome,
        'title': 'Sigue Evaluando',
        'description':
            'Cada evaluación te ayuda a entender mejor tus patrones emocionales.',
        'color': Colors.deepPurple,
      });
    }

    return insights.take(2).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            expandedHeight: 120,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                'Mi Progreso',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.deepPurple.shade600,
                      Colors.purple.shade500,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: _isLoading
                ? _buildLoadingState()
                : Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _buildTimeFrameSelector(),
                        const SizedBox(height: 16),
                        _buildStatsGrid(),
                        const SizedBox(height: 16),
                        _buildMoodChart(),
                        const SizedBox(height: 16),
                        _buildInsights(),
                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Container(
      height: 400,
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text(
              'Cargando tus estadísticas...',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeFrameSelector() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _TimeFrameButton(
              text: 'Semana',
              isSelected: _selectedTimeFrame == 0,
              onTap: () => setState(() => _selectedTimeFrame = 0),
            ),
          ),
          Expanded(
            child: _TimeFrameButton(
              text: 'Mes',
              isSelected: _selectedTimeFrame == 1,
              onTap: () => setState(() => _selectedTimeFrame = 1),
            ),
          ),
          Expanded(
            child: _TimeFrameButton(
              text: 'Año',
              isSelected: _selectedTimeFrame == 2,
              onTap: () => setState(() => _selectedTimeFrame = 2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid() {
    return SizedBox(
      height: 180,
      child: GridView(
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.3,
        ),
        children: [
          _StatCard(
            title: 'Días Consecutivos',
            value: '${_stats['consecutiveDays'] ?? 0}',
            subtitle: 'Evaluaciones seguidas',
            color: Colors.green,
            icon: Icons.trending_up,
          ),
          _StatCard(
            title: 'Estado Promedio',
            value: _stats['averageMood'] ?? '3.0',
            subtitle: 'De 5 puntos',
            color: Colors.blue,
            icon: Icons.psychology,
          ),
          _StatCard(
            title: 'Evaluaciones',
            value: '${_stats['totalEvaluaciones'] ?? 0}',
            subtitle: 'Total realizadas',
            color: Colors.orange,
            icon: Icons.assignment,
          ),
          _StatCard(
            title: 'Notas',
            value: '${_stats['totalNotes'] ?? 0}',
            subtitle: 'En tu diario',
            color: Colors.purple,
            icon: Icons.book,
          ),
        ],
      ),
    );
  }

  Widget _buildMoodChart() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '📊 Evolución Semanal',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.deepPurple,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 150,
            child: _moodData.isEmpty
                ? _buildEmptyChart()
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: _moodData.map((data) {
                      final isToday =
                          (data['date'] as DateTime).day == DateTime.now().day;
                      return _MoodBar(
                        day: data['day'] as String,
                        dayNumber: data['dayNumber'] as String,
                        value: (data['mood'] as double).toInt(),
                        color: data['color'] as Color,
                        maxValue: 5,
                        hasData: data['hasData'] as bool,
                        isToday: isToday,
                      );
                    }).toList(),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyChart() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.bar_chart, size: 40, color: Colors.grey.shade300),
          const SizedBox(height: 8),
          Text(
            'Completa evaluaciones para ver tu progreso',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildInsights() {
    final insights = _getInsights();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '💡 Insights Personalizados',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.deepPurple,
            ),
          ),
          const SizedBox(height: 12),
          Column(
            children: insights.map((insight) {
              return Column(
                children: [
                  _InsightItem(
                    icon: insight['icon'] as IconData,
                    title: insight['title'] as String,
                    description: insight['description'] as String,
                    color: insight['color'] as Color,
                  ),
                  if (insights.indexOf(insight) < insights.length - 1)
                    const SizedBox(height: 8),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _TimeFrameButton extends StatelessWidget {
  final String text;
  final bool isSelected;
  final VoidCallback onTap;

  const _TimeFrameButton({
    required this.text,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.deepPurple : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey,
            fontWeight: FontWeight.w600,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final Color color;
  final IconData icon;

  const _StatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 16),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 8,
                color: Colors.grey.shade500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoodBar extends StatelessWidget {
  final String day;
  final String dayNumber;
  final int value;
  final Color color;
  final int maxValue;
  final bool hasData;
  final bool isToday;

  const _MoodBar({
    required this.day,
    required this.dayNumber,
    required this.value,
    required this.color,
    required this.maxValue,
    required this.hasData,
    required this.isToday,
  });

  @override
  Widget build(BuildContext context) {
    final height = (value / maxValue) * 100;
    final displayColor = hasData ? color : Colors.grey.shade300;

    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          value.toString(),
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: displayColor,
          ),
        ),
        const SizedBox(height: 3),
        Container(
          width: 20,
          height: height,
          decoration: BoxDecoration(
            color: displayColor,
            borderRadius: BorderRadius.circular(5),
            gradient: hasData
                ? LinearGradient(
                    colors: [displayColor, displayColor.withOpacity(0.7)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  )
                : null,
            border:
                isToday ? Border.all(color: Colors.deepPurple, width: 2) : null,
          ),
        ),
        const SizedBox(height: 5),
        Column(
          children: [
            Text(
              day,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: isToday ? Colors.deepPurple : Colors.grey,
              ),
            ),
            Text(
              dayNumber,
              style: TextStyle(
                fontSize: 8,
                color: isToday ? Colors.deepPurple : Colors.grey.shade500,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _InsightItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final Color color;

  const _InsightItem({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.grey.shade700,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
