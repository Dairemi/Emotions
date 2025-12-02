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

  int _selectedTimeFrame = 0; // 0: Semana, 1: Mes
  List<Map<String, dynamic>> _moodData = [];
  Map<String, dynamic> _stats = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadStatsData();
    });
  }

  @override
  void dispose() {
    // Limpiar cualquier recurso si es necesario
    super.dispose();
  }

  Future<void> _loadStatsData() async {
    if (_user == null) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
      return;
    }

    if (mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final evaluationsSnapshot = await _firestore
          .collection('users')
          .doc(_user!.uid)
          .collection('evaluations')
          .orderBy('createdAt', descending: true)
          .get();

      final notesSnapshot = await _firestore
          .collection('users')
          .doc(_user!.uid)
          .collection('notes')
          .orderBy('createdAt', descending: true)
          .get();

      final chatsSnapshot = await _firestore
          .collection('users')
          .doc(_user!.uid)
          .collection('chats')
          .orderBy('createdAt', descending: true)
          .get();

      if (mounted) {
        _processData(
            evaluationsSnapshot.docs, notesSnapshot.docs, chatsSnapshot.docs);
      }
    } catch (e) {
      print('Error cargando estadísticas: $e');
      if (mounted) {
        _setDefaultData();
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _processData(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> evaluations,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> notes,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> chats,
  ) {
    if (!mounted) return;

    if (_selectedTimeFrame == 0) {
      _processWeeklyData(evaluations, notes, chats);
    } else {
      _processMonthlyData(evaluations, notes, chats);
    }
  }

  void _processWeeklyData(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> evaluations,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> notes,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> chats,
  ) {
    if (!mounted) return;

    if (evaluations.isEmpty) {
      _setDefaultData();
      return;
    }

    final moodValues = {
      'muy_bajo': 1,
      'bajo': 2,
      'moderado': 3,
      'alto': 4,
      'muy_alto': 5,
    };

    final weekDays = _getCurrentWeekDays();
    _moodData = [];

    for (int i = 0; i < weekDays.length; i++) {
      final dayData = weekDays[i];
      final dayDate = dayData['date'] as DateTime;
      final dayName = dayData['dayName'] as String;
      final dayNumber = dayData['dayNumber'] as String;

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

    _calculateStats(evaluations, notes, chats, true);
  }

  void _processMonthlyData(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> evaluations,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> notes,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> chats,
  ) {
    if (!mounted) return;

    if (evaluations.isEmpty) {
      _setDefaultDataForMonth();
      return;
    }

    final moodValues = {
      'muy_bajo': 1,
      'bajo': 2,
      'moderado': 3,
      'alto': 4,
      'muy_alto': 5,
    };

    final months = _getLastMonths(6); // Últimos 6 meses
    _moodData = [];

    for (final monthData in months) {
      final monthName = monthData['monthName'] as String;
      final monthNumber = monthData['monthNumber'] as String;
      final monthDate = monthData['date'] as DateTime;

      // Filtrar evaluaciones de este mes
      final evaluationsThisMonth = evaluations.where((eval) {
        final evalData = eval.data();
        final evalDate = evalData['createdAt'] as Timestamp?;
        if (evalDate == null) return false;

        final evalDateTime = evalDate.toDate();
        return evalDateTime.year == monthDate.year &&
            evalDateTime.month == monthDate.month;
      }).toList();

      double averageMood = 3.0;
      bool hasData = evaluationsThisMonth.isNotEmpty;

      if (hasData) {
        final moods = evaluationsThisMonth.map((eval) {
          final data = eval.data();
          final mood = data['detectedMood'] ?? 'moderado';
          return (moodValues[mood] ?? 3).toDouble();
        }).toList();

        averageMood = moods.reduce((a, b) => a + b) / moods.length;
      }

      _moodData.add({
        'day': monthName,
        'dayNumber': monthNumber,
        'date': monthDate,
        'mood': averageMood,
        'color': _getMoodColor(averageMood.round()),
        'hasData': hasData,
      });
    }

    _calculateStats(evaluations, notes, chats, false);
  }

  void _calculateStats(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> evaluations,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> notes,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> chats,
    bool isWeekly,
  ) {
    if (!mounted) return;

    final moodValues = {
      'muy_bajo': 1,
      'bajo': 2,
      'moderado': 3,
      'alto': 4,
      'muy_alto': 5,
    };

    // Calcular estadísticas generales
    final allMoods = <double>[];
    for (final eval in evaluations) {
      final data = eval.data();
      final mood = data['detectedMood'] ?? 'moderado';
      allMoods.add((moodValues[mood] ?? 3).toDouble());
    }

    final averageMood = allMoods.isNotEmpty
        ? (allMoods.reduce((a, b) => a + b) / allMoods.length)
        : 3.0;

    int consecutiveDays = _calculateConsecutiveDays(evaluations);

    final moodCounts = <String, int>{};
    for (final eval in evaluations) {
      final data = eval.data();
      final mood = data['detectedMood'] ?? 'moderado';
      moodCounts[mood] = (moodCounts[mood] ?? 0) + 1;
    }

    String mostCommonMood = 'moderado';
    int maxCount = 0;
    moodCounts.forEach((mood, count) {
      if (count > maxCount) {
        maxCount = count;
        mostCommonMood = mood;
      }
    });

    // Estadísticas de notas
    int notesCount = 0;
    if (isWeekly) {
      final now = DateTime.now();
      final weekAgo = now.subtract(const Duration(days: 7));
      notesCount = notes.where((note) {
        final noteData = note.data();
        final noteDate = noteData['createdAt'] as Timestamp?;
        if (noteDate == null) return false;
        return noteDate.toDate().isAfter(weekAgo);
      }).length;
    } else {
      notesCount = notes.length;
    }

    // Estadísticas de chats
    int chatsCount = 0;
    int totalMessages = 0;

    for (final chat in chats) {
      final chatData = chat.data();
      final messages = chatData['messages'] as List<dynamic>? ?? [];

      if (isWeekly) {
        final now = DateTime.now();
        final weekAgo = now.subtract(const Duration(days: 7));
        final chatDate = chatData['createdAt'] as Timestamp?;

        if (chatDate != null && chatDate.toDate().isAfter(weekAgo)) {
          chatsCount++;
          totalMessages += messages.length;
        }
      } else {
        chatsCount++;
        totalMessages += messages.length;
      }
    }

    if (mounted) {
      setState(() {
        _stats = {
          'consecutiveDays': consecutiveDays,
          'averageMood': averageMood.toStringAsFixed(1),
          'totalEvaluaciones': isWeekly
              ? evaluations.where((eval) {
                  final evalData = eval.data();
                  final evalDate = evalData['createdAt'] as Timestamp?;
                  if (evalDate == null) return false;
                  final weekAgo =
                      DateTime.now().subtract(const Duration(days: 7));
                  return evalDate.toDate().isAfter(weekAgo);
                }).length
              : evaluations.length,
          'totalNotes': notesCount,
          'totalChats': chatsCount,
          'totalMessages': totalMessages,
          'mostCommonMood': mostCommonMood,
          'lastEvaluation': evaluations.isNotEmpty
              ? (evaluations.first.data()['detectedMood'] ?? 'moderado')
              : 'moderado',
        };
      });
    }
  }

  List<Map<String, dynamic>> _getCurrentWeekDays() {
    final now = DateTime.now();
    final currentWeekDay = now.weekday;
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

  List<Map<String, dynamic>> _getLastMonths(int count) {
    final now = DateTime.now();
    List<Map<String, dynamic>> months = [];

    final monthNames = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic'
    ];

    for (int i = count - 1; i >= 0; i--) {
      final date = DateTime(now.year, now.month - i, 1);
      months.add({
        'date': date,
        'monthName': monthNames[date.month - 1],
        'monthNumber': DateFormat('MM').format(date),
      });
    }

    return months;
  }

  int _calculateConsecutiveDays(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> evaluations) {
    if (evaluations.isEmpty) return 0;

    int consecutive = 0;
    final now = DateTime.now();
    var currentDate = DateTime(now.year, now.month, now.day);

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
    if (!mounted) return;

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

    if (mounted) {
      setState(() {
        _stats = {
          'consecutiveDays': 0,
          'averageMood': '3.0',
          'totalEvaluaciones': 0,
          'totalNotes': 0,
          'totalChats': 0,
          'totalMessages': 0,
          'mostCommonMood': 'moderado',
          'lastEvaluation': 'Sin datos',
        };
      });
    }
  }

  void _setDefaultDataForMonth() {
    if (!mounted) return;

    final months = _getLastMonths(6);

    _moodData = months.map((month) {
      return {
        'day': month['monthName'] as String,
        'dayNumber': month['monthNumber'] as String,
        'date': month['date'] as DateTime,
        'mood': 3.0,
        'color': Colors.amber,
        'hasData': false,
      };
    }).toList();

    if (mounted) {
      setState(() {
        _stats = {
          'consecutiveDays': 0,
          'averageMood': '3.0',
          'totalEvaluaciones': 0,
          'totalNotes': 0,
          'totalChats': 0,
          'totalMessages': 0,
          'mostCommonMood': 'moderado',
          'lastEvaluation': 'Sin datos',
        };
      });
    }
  }

  Color _getMoodColor(int moodValue) {
    switch (moodValue) {
      case 1:
        return const Color(0xFFFF6B6B);
      case 2:
        return const Color(0xFFFFA726);
      case 3:
        return const Color(0xFFFFD166);
      case 4:
        return const Color(0xFF06D6A0);
      case 5:
        return const Color(0xFF118AB2);
      default:
        return Colors.grey;
    }
  }

  String _getMoodEmoji(int moodValue) {
    switch (moodValue) {
      case 1:
        return '😔';
      case 2:
        return '😕';
      case 3:
        return '😐';
      case 4:
        return '😊';
      case 5:
        return '🤩';
      default:
        return '😐';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: _isLoading
          ? _buildLoadingState()
          : SafeArea(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverAppBar(
                    expandedHeight: 120,
                    floating: false,
                    pinned: true,
                    flexibleSpace: FlexibleSpaceBar(
                      title: Text(
                        'Mi Progreso',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.3),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                      centerTitle: true,
                      background: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              const Color(0xFF667EEA),
                              const Color(0xFF764BA2),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SliverList(
                    delegate: SliverChildListDelegate([
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _buildTimeFrameSelector(),
                            const SizedBox(height: 20),
                            _buildStatsGrid(),
                            const SizedBox(height: 20),
                            _buildMoodChart(),
                            const SizedBox(height: 20),
                            _buildActivityStats(),
                            const SizedBox(height: 20),
                            _buildInsights(),
                            const SizedBox(height: 30),
                          ],
                        ),
                      ),
                    ]),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildLoadingState() {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: const Color(0xFF667EEA).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation(Color(0xFF667EEA)),
                  strokeWidth: 3,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Cargando tus estadísticas...',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimeFrameSelector() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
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
              onTap: () {
                if (!mounted) return;
                setState(() {
                  _selectedTimeFrame = 0;
                  _isLoading = true;
                });
                _loadStatsData();
              },
            ),
          ),
          Expanded(
            child: _TimeFrameButton(
              text: 'Mes',
              isSelected: _selectedTimeFrame == 1,
              onTap: () {
                if (!mounted) return;
                setState(() {
                  _selectedTimeFrame = 1;
                  _isLoading = true;
                });
                _loadStatsData();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid() {
    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.3,
      ),
      children: [
        _StatCard(
          title: 'Días Consecutivos',
          value: '${_stats['consecutiveDays'] ?? 0}',
          subtitle: 'Evaluaciones seguidas',
          color: const Color(0xFF06D6A0),
          icon: Icons.trending_up,
          emoji: '📅',
        ),
        _StatCard(
          title: 'Estado Promedio',
          value: _stats['averageMood'] ?? '3.0',
          subtitle: 'De 5 puntos',
          color: const Color(0xFF118AB2),
          icon: Icons.psychology,
          emoji: _getMoodEmoji(
              double.parse(_stats['averageMood'] ?? '3.0').round()),
        ),
        _StatCard(
          title: 'Evaluaciones',
          value: '${_stats['totalEvaluaciones'] ?? 0}',
          subtitle: _selectedTimeFrame == 0 ? 'Esta semana' : 'Este mes',
          color: const Color(0xFFF3722C),
          icon: Icons.assignment,
          emoji: '📊',
        ),
        _StatCard(
          title: 'Notas',
          value: '${_stats['totalNotes'] ?? 0}',
          subtitle: _selectedTimeFrame == 0 ? 'Esta semana' : 'Este mes',
          color: const Color(0xFF7209B7),
          icon: Icons.book,
          emoji: '📝',
        ),
      ],
    );
  }

  Widget _buildActivityStats() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF667EEA).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.analytics,
                    color: Color(0xFF667EEA), size: 18),
              ),
              const SizedBox(width: 10),
              Text(
                _selectedTimeFrame == 0
                    ? 'Actividad Esta Semana'
                    : 'Actividad Este Mes',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2D3748),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _ActivityItem(
                value: '${_stats['totalChats'] ?? 0}',
                label: 'Conversaciones',
                icon: Icons.chat,
                color: const Color(0xFF118AB2),
                emoji: '💬',
              ),
              _ActivityItem(
                value: '${_stats['totalMessages'] ?? 0}',
                label: 'Mensajes',
                icon: Icons.message,
                color: const Color(0xFF06D6A0),
                emoji: '💭',
              ),
              _ActivityItem(
                value: _stats['mostCommonMood'] == 'moderado'
                    ? 'Equilibrado'
                    : _getMoodText(_stats['mostCommonMood']),
                label: 'Estado común',
                icon: Icons.emoji_emotions,
                color: const Color(0xFFF3722C),
                emoji: _getMoodEmoji(_getMoodValue(_stats['mostCommonMood'])),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMoodChart() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF06D6A0).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.show_chart,
                    color: Color(0xFF06D6A0), size: 18),
              ),
              const SizedBox(width: 10),
              Text(
                _selectedTimeFrame == 0
                    ? 'Evolución Semanal'
                    : 'Evolución Mensual (Últimos 6 meses)',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2D3748),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 160,
            child: _moodData.isEmpty
                ? _buildEmptyChart()
                : Column(
                    children: [
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: _moodData.map((data) {
                            final isCurrent = _selectedTimeFrame == 0
                                ? (data['date'] as DateTime).day ==
                                    DateTime.now().day
                                : (data['date'] as DateTime).month ==
                                    DateTime.now().month;

                            return _MoodBar(
                              day: data['day'] as String,
                              dayNumber: data['dayNumber'] as String,
                              value: (data['mood'] as double).toInt(),
                              color: data['color'] as Color,
                              maxValue: 5,
                              hasData: data['hasData'] as bool,
                              isToday: isCurrent,
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 3,
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              const Color(0xFF667EEA).withOpacity(0.3),
                              const Color(0xFF764BA2).withOpacity(0.3),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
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
            'Completa evaluaciones\npara ver tu progreso',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w500,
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
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF7209B7).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.lightbulb,
                    color: Color(0xFF7209B7), size: 18),
              ),
              const SizedBox(width: 10),
              const Text(
                'Insights Personalizados',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2D3748),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Column(
            children: insights.map((insight) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _InsightItem(
                  icon: insight['icon'] as IconData,
                  title: insight['title'] as String,
                  description: insight['description'] as String,
                  color: insight['color'] as Color,
                  emoji: insight['emoji'] as String,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  String _getMoodText(String mood) {
    switch (mood) {
      case 'muy_alto':
        return 'Excelente';
      case 'alto':
        return 'Alto';
      case 'moderado':
        return 'Moderado';
      case 'bajo':
        return 'Bajo';
      case 'muy_bajo':
        return 'Muy bajo';
      default:
        return 'Moderado';
    }
  }

  int _getMoodValue(String mood) {
    switch (mood) {
      case 'muy_alto':
        return 5;
      case 'alto':
        return 4;
      case 'moderado':
        return 3;
      case 'bajo':
        return 2;
      case 'muy_bajo':
        return 1;
      default:
        return 3;
    }
  }

  List<Map<String, dynamic>> _getInsights() {
    final lastMood = _stats['lastEvaluation'] ?? 'moderado';
    final avgMood = double.tryParse(_stats['averageMood'] ?? '3.0') ?? 3.0;
    final consecutiveDays = _stats['consecutiveDays'] ?? 0;
    final totalNotes = _stats['totalNotes'] ?? 0;
    final totalMessages = _stats['totalMessages'] ?? 0;
    final totalEvaluations = _stats['totalEvaluaciones'] ?? 0;

    List<Map<String, dynamic>> insights = [];

    if (lastMood == 'muy_bajo' || lastMood == 'bajo') {
      insights.add({
        'icon': Icons.self_improvement,
        'title': 'Cuidado Emocional',
        'description':
            'Tu estado actual sugiere que podrías beneficiarte de técnicas de relajación y autocuidado.',
        'color': const Color(0xFF118AB2),
        'emoji': '🧘‍♀️',
      });
    } else if (lastMood == 'muy_alto' || lastMood == 'alto') {
      insights.add({
        'icon': Icons.emoji_emotions,
        'title': '¡Excelente Estado!',
        'description':
            'Mantén tus hábitos positivos y comparte tu energía con los demás.',
        'color': const Color(0xFF06D6A0),
        'emoji': '🌟',
      });
    }

    if (consecutiveDays >= (_selectedTimeFrame == 0 ? 7 : 30)) {
      insights.add({
        'icon': Icons.trending_up,
        'title': 'Consistencia Notable',
        'description':
            'Llevas $consecutiveDays días evaluando tu estado. ¡Sigue así!',
        'color': const Color(0xFF7209B7),
        'emoji': '🔥',
      });
    }

    if (totalNotes >= (_selectedTimeFrame == 0 ? 3 : 10)) {
      insights.add({
        'icon': Icons.book,
        'title':
            _selectedTimeFrame == 0 ? 'Diario Activo' : 'Diario Muy Activo',
        'description':
            'Has escrito $totalNotes notas ${_selectedTimeFrame == 0 ? 'esta semana' : 'este mes'}. La reflexión escrita es muy beneficiosa.',
        'color': const Color(0xFFF3722C),
        'emoji': '📝',
      });
    }

    if (totalMessages >= (_selectedTimeFrame == 0 ? 10 : 50)) {
      insights.add({
        'icon': Icons.chat,
        'title': 'Comunicación Constante',
        'description':
            '$totalMessages mensajes ${_selectedTimeFrame == 0 ? 'esta semana' : 'este mes'} muestran tu compromiso.',
        'color': const Color(0xFF277DA1),
        'emoji': '💬',
      });
    }

    if (avgMood >= 4.0) {
      insights.add({
        'icon': Icons.psychology,
        'title': 'Bienestar Sólido',
        'description':
            'Tu promedio de ${avgMood.toStringAsFixed(1)} indica un buen equilibrio emocional.',
        'color': const Color(0xFF06D6A0),
        'emoji': '💪',
      });
    } else if (avgMood <= 2.5) {
      insights.add({
        'icon': Icons.health_and_safety,
        'title': 'Atención Recomendada',
        'description':
            'Considera practicar más actividades que mejoren tu estado de ánimo.',
        'color': const Color(0xFFFFA726),
        'emoji': '💡',
      });
    }

    if (_selectedTimeFrame == 1 && totalEvaluations >= 15) {
      insights.add({
        'icon': Icons.assessment,
        'title': 'Seguimiento Mensual',
        'description':
            'Has completado $totalEvaluations evaluaciones este mes. Excelente trabajo de seguimiento.',
        'color': const Color(0xFF667EEA),
        'emoji': '📈',
      });
    }

    if (insights.isEmpty) {
      insights.add({
        'icon': Icons.auto_awesome,
        'title': 'Sigue Evaluando',
        'description':
            'Cada evaluación te ayuda a entender mejor tus patrones emocionales.',
        'color': const Color(0xFF7209B7),
        'emoji': '✨',
      });
    }

    return insights.take(3).toList();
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: isSelected ? null : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey.shade600,
            fontWeight: FontWeight.w600,
            fontSize: 13,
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
  final String emoji;

  const _StatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.color,
    required this.icon,
    required this.emoji,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withOpacity(0.1),
            color.withOpacity(0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 16),
                ),
                Text(
                  emoji,
                  style: const TextStyle(fontSize: 14),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: color,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF718096),
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 9,
                    color: Colors.grey.shade500,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityItem extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color color;
  final String emoji;

  const _ActivityItem({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
    required this.emoji,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color.withOpacity(0.15), color.withOpacity(0.05)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            shape: BoxShape.circle,
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                emoji,
                style: const TextStyle(fontSize: 14),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            color: Color(0xFF718096),
            fontWeight: FontWeight.w500,
          ),
          textAlign: TextAlign.center,
        ),
      ],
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
        Container(
          width: 20,
          height: height,
          decoration: BoxDecoration(
            gradient: hasData
                ? LinearGradient(
                    colors: [displayColor, displayColor.withOpacity(0.7)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  )
                : null,
            color: !hasData ? displayColor : null,
            borderRadius: BorderRadius.circular(6),
            boxShadow: hasData
                ? [
                    BoxShadow(
                      color: displayColor.withOpacity(0.3),
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          decoration: BoxDecoration(
            color: isToday ? const Color(0xFF667EEA) : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Column(
            children: [
              Text(
                day,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: isToday ? Colors.white : Colors.grey.shade600,
                ),
              ),
              Text(
                dayNumber,
                style: TextStyle(
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                  color: isToday ? Colors.white : Colors.grey.shade500,
                ),
              ),
            ],
          ),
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
  final String emoji;

  const _InsightItem({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
    required this.emoji,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withOpacity(0.08),
            color.withOpacity(0.03),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  emoji,
                  style: const TextStyle(fontSize: 14),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 11,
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
