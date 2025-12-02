import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:mindful/services/auth_service.dart';
import 'package:mindful/services/gemini_service.dart';
import 'package:mindful/screens/chat_bot_page.dart';
import 'package:mindful/screens/profile_screen.dart';
import 'package:mindful/screens/notes_screen.dart';
import 'package:mindful/screens/stats_screen.dart';
import 'package:mindful/screens/specialists_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;
  final AuthService _authService = AuthService();
  final GeminiService _geminiService = GeminiService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late AnimationController _animationController;
  int _currentStep = 0;
  String _dailyQuote =
      "Completa la evaluación psicológica para recibir tu frase personalizada";
  bool _testCompleted = false;
  bool _isGeneratingQuote = false;
  bool _loadingEvaluation = true;
  bool _isSelecting = false;

  Map<String, String?> _responses = {
    'satisfaction': null,
    'resilience': null,
    'self_perception': null,
    'emotional_management': null,
    'social_connection': null,
    'purpose': null,
    'self_care': null,
    'emotional_balance': null,
    'personal_growth': null,
    'wellbeing': null,
  };

  final List<Map<String, dynamic>> _testSteps = [
    {
      'question': '¿Cómo evalúas tu nivel de satisfacción vital general?',
      'subtitle': 'Considera tu satisfacción con la vida en general',
      'key': 'satisfaction',
      'options': [
        {
          'value': 'muy_alto',
          'emoji': '🌟',
          'text': 'Muy satisfecho, vida plena',
          'color': Colors.green,
          'score': 5
        },
        {
          'value': 'alto',
          'emoji': '😊',
          'text': 'Satisfecho en la mayoría de áreas',
          'color': Colors.lightGreen,
          'score': 4
        },
        {
          'value': 'moderado',
          'emoji': '😐',
          'text': 'Satisfacción equilibrada',
          'color': Colors.amber,
          'score': 3
        },
        {
          'value': 'bajo',
          'emoji': '😔',
          'text': 'Poca satisfacción general',
          'color': Colors.orange,
          'score': 2
        },
        {
          'value': 'muy_bajo',
          'emoji': '😞',
          'text': 'Muy insatisfecho con mi vida',
          'color': Colors.red,
          'score': 1
        },
      ],
    },
    {
      'question': '¿Cómo manejas las adversidades y desafíos?',
      'subtitle': 'Evalúa tu capacidad de resiliencia emocional',
      'key': 'resilience',
      'options': [
        {
          'value': 'muy_alto',
          'emoji': '💪',
          'text': 'Me recupero rápido y aprendo',
          'color': Colors.green,
          'score': 5
        },
        {
          'value': 'alto',
          'emoji': '🛡️',
          'text': 'Me adapto bien a los cambios',
          'color': Colors.lightGreen,
          'score': 4
        },
        {
          'value': 'moderado',
          'emoji': '⚖️',
          'text': 'A veces me cuesta adaptarme',
          'color': Colors.amber,
          'score': 3
        },
        {
          'value': 'bajo',
          'emoji': '🌊',
          'text': 'Me afectan significativamente',
          'color': Colors.orange,
          'score': 2
        },
        {
          'value': 'muy_bajo',
          'emoji': '🌀',
          'text': 'Me siento abrumado fácilmente',
          'color': Colors.red,
          'score': 1
        },
      ],
    },
    {
      'question': '¿Cómo te percibes a ti mismo/a?',
      'subtitle': 'Reflexiona sobre tu autoconcepto y autoestima',
      'key': 'self_perception',
      'options': [
        {
          'value': 'muy_alto',
          'emoji': '👑',
          'text': 'Me valoro y acepto plenamente',
          'color': Colors.green,
          'score': 5
        },
        {
          'value': 'alto',
          'emoji': '⭐',
          'text': 'Tengo buena autoimagen',
          'color': Colors.lightGreen,
          'score': 4
        },
        {
          'value': 'moderado',
          'emoji': '👤',
          'text': 'Autoestima fluctuante',
          'color': Colors.amber,
          'score': 3
        },
        {
          'value': 'bajo',
          'emoji': '🎭',
          'text': 'Dudo frecuentemente de mí mismo',
          'color': Colors.orange,
          'score': 2
        },
        {
          'value': 'muy_bajo',
          'emoji': '📉',
          'text': 'Baja autoestima constante',
          'color': Colors.red,
          'score': 1
        },
      ],
    },
    {
      'question': '¿Cómo gestionas tus emociones intensas?',
      'subtitle': 'Evalúa tu inteligencia emocional',
      'key': 'emotional_management',
      'options': [
        {
          'value': 'muy_alto',
          'emoji': '🎯',
          'text': 'Las identifico y manejo adecuadamente',
          'color': Colors.green,
          'score': 5
        },
        {
          'value': 'alto',
          'emoji': '🌈',
          'text': 'Generalmente las manejo bien',
          'color': Colors.lightGreen,
          'score': 4
        },
        {
          'value': 'moderado',
          'emoji': '🌤️',
          'text': 'A veces me desbordan',
          'color': Colors.amber,
          'score': 3
        },
        {
          'value': 'bajo',
          'emoji': '🌪️',
          'text': 'Me cuesta regularlas',
          'color': Colors.orange,
          'score': 2
        },
        {
          'value': 'muy_bajo',
          'emoji': '🔥',
          'text': 'Frecuentemente me controlan',
          'color': Colors.red,
          'score': 1
        },
      ],
    },
    {
      'question': '¿Cómo es tu nivel de conexión con los demás?',
      'subtitle': 'Considera tus relaciones significativas',
      'key': 'social_connection',
      'options': [
        {
          'value': 'muy_alto',
          'emoji': '🤝',
          'text': 'Conexiones profundas y apoyadoras',
          'color': Colors.green,
          'score': 5
        },
        {
          'value': 'alto',
          'emoji': '👥',
          'text': 'Buena red de apoyo social',
          'color': Colors.lightGreen,
          'score': 4
        },
        {
          'value': 'moderado',
          'emoji': '🙂',
          'text': 'Algunas relaciones satisfactorias',
          'color': Colors.amber,
          'score': 3
        },
        {
          'value': 'bajo',
          'emoji': '🚶',
          'text': 'Pocas conexiones significativas',
          'color': Colors.orange,
          'score': 2
        },
        {
          'value': 'muy_bajo',
          'emoji': '🏝️',
          'text': 'Aislamiento o desconexión',
          'color': Colors.red,
          'score': 1
        },
      ],
    },
    {
      'question': '¿Sientes que tu vida tiene propósito y significado?',
      'subtitle': 'Reflexiona sobre tu sentido de dirección vital',
      'key': 'purpose',
      'options': [
        {
          'value': 'muy_alto',
          'emoji': '🎯',
          'text': 'Claro propósito y dirección',
          'color': Colors.green,
          'score': 5
        },
        {
          'value': 'alto',
          'emoji': '🧭',
          'text': 'Siento que mi vida tiene sentido',
          'color': Colors.lightGreen,
          'score': 4
        },
        {
          'value': 'moderado',
          'emoji': '🔍',
          'text': 'En búsqueda de significado',
          'color': Colors.amber,
          'score': 3
        },
        {
          'value': 'bajo',
          'emoji': '❓',
          'text': 'Poco sentido de propósito',
          'color': Colors.orange,
          'score': 2
        },
        {
          'value': 'muy_bajo',
          'emoji': '🌫️',
          'text': 'Falta de dirección y significado',
          'color': Colors.red,
          'score': 1
        },
      ],
    },
    {
      'question': '¿Cómo practicas el autocuidado?',
      'subtitle': 'Evalúa tu atención a necesidades físicas y emocionales',
      'key': 'self_care',
      'options': [
        {
          'value': 'muy_alto',
          'emoji': '💖',
          'text': 'Priorizo consistentemente mi bienestar',
          'color': Colors.green,
          'score': 5
        },
        {
          'value': 'alto',
          'emoji': '🌿',
          'text': 'Me cuido regularmente',
          'color': Colors.lightGreen,
          'score': 4
        },
        {
          'value': 'moderado',
          'emoji': '⚖️',
          'text': 'Autocuidado intermitente',
          'color': Colors.amber,
          'score': 3
        },
        {
          'value': 'bajo',
          'emoji': '⏰',
          'text': 'Descuido mis necesidades frecuentemente',
          'color': Colors.orange,
          'score': 2
        },
        {
          'value': 'muy_bajo',
          'emoji': '💔',
          'text': 'Negligencia constante del autocuidado',
          'color': Colors.red,
          'score': 1
        },
      ],
    },
    {
      'question': '¿Cómo describirías tu equilibrio emocional?',
      'subtitle': 'Considera la estabilidad de tus estados emocionales',
      'key': 'emotional_balance',
      'options': [
        {
          'value': 'muy_alto',
          'emoji': '☯️',
          'text': 'Muy equilibrado y estable',
          'color': Colors.green,
          'score': 5
        },
        {
          'value': 'alto',
          'emoji': '⚖️',
          'text': 'Generalmente estable',
          'color': Colors.lightGreen,
          'score': 4
        },
        {
          'value': 'moderado',
          'emoji': '🎭',
          'text': 'Altibajos emocionales ocasionales',
          'color': Colors.amber,
          'score': 3
        },
        {
          'value': 'bajo',
          'emoji': '🎢',
          'text': 'Frecuentes cambios emocionales',
          'color': Colors.orange,
          'score': 2
        },
        {
          'value': 'muy_bajo',
          'emoji': '🌊',
          'text': 'Gran inestabilidad emocional',
          'color': Colors.red,
          'score': 1
        },
      ],
    },
    {
      'question': '¿Sientes que estás creciendo como persona?',
      'subtitle': 'Evalúa tu desarrollo y aprendizaje personal',
      'key': 'personal_growth',
      'options': [
        {
          'value': 'muy_alto',
          'emoji': '🌱',
          'text': 'Crecimiento constante y significativo',
          'color': Colors.green,
          'score': 5
        },
        {
          'value': 'alto',
          'emoji': '📈',
          'text': 'Progreso evidente en mi desarrollo',
          'color': Colors.lightGreen,
          'score': 4
        },
        {
          'value': 'moderado',
          'emoji': '🔄',
          'text': 'Algunos avances con estancamientos',
          'color': Colors.amber,
          'score': 3
        },
        {
          'value': 'bajo',
          'emoji': '⏸️',
          'text': 'Poco crecimiento reciente',
          'color': Colors.orange,
          'score': 2
        },
        {
          'value': 'muy_bajo',
          'emoji': '📉',
          'text': 'Estancamiento o retroceso personal',
          'color': Colors.red,
          'score': 1
        },
      ],
    },
    {
      'question': '¿Cómo calificarías tu bienestar psicológico general?',
      'subtitle': 'Evaluación integral de tu salud mental',
      'key': 'wellbeing',
      'options': [
        {
          'value': 'muy_alto',
          'emoji': '💫',
          'text': 'Excelente salud mental y bienestar',
          'color': Colors.green,
          'score': 5
        },
        {
          'value': 'alto',
          'emoji': '😊',
          'text': 'Buena salud psicológica general',
          'color': Colors.lightGreen,
          'score': 4
        },
        {
          'value': 'moderado',
          'emoji': '😐',
          'text': 'Bienestar psicológico aceptable',
          'color': Colors.amber,
          'score': 3
        },
        {
          'value': 'bajo',
          'emoji': '😔',
          'text': 'Bienestar psicológico comprometido',
          'color': Colors.orange,
          'score': 2
        },
        {
          'value': 'muy_bajo',
          'emoji': '😞',
          'text': 'Salud mental significativamente afectada',
          'color': Colors.red,
          'score': 1
        },
      ],
    },
  ];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _checkTodaysEvaluation();
  }

  Future<void> _checkTodaysEvaluation() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        setState(() => _loadingEvaluation = false);
        return;
      }

      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

      final querySnapshot = await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('evaluations')
          .where('date', isEqualTo: today)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final evaluation = querySnapshot.docs.first.data();
        setState(() {
          _testCompleted = true;
          _responses = Map<String, String?>.from(evaluation['responses'] ?? {});
          _dailyQuote = evaluation['aiQuote'] ??
              "Ya completaste tu evaluación de hoy. ¡Bien hecho! ✅";
        });
      }
    } catch (e) {
      print('❌ Error verificando evaluación: $e');
    } finally {
      setState(() => _loadingEvaluation = false);
    }
  }

  void _selectOption(String key, String value) {
    if (_isSelecting) {
      print('⚠️ Selección en progreso, ignorando clic rápido');
      return;
    }

    _isSelecting = true;

    try {
      _animationController.forward(from: 0.0);
      setState(() => _responses[key] = value);

      if (_currentStep < _testSteps.length - 1) {
        Future.delayed(const Duration(milliseconds: 400), () {
          if (mounted) {
            setState(() {
              _currentStep++;
              _isSelecting = false;
            });
            _animationController.forward(from: 0.0);
          }
        });
      } else {
        _completeTest();
      }
    } catch (e) {
      print('❌ Error en _selectOption: $e');
      _isSelecting = false;
    }
  }

  Future<void> _completeTest() async {
    try {
      setState(() {
        _testCompleted = true;
        _isGeneratingQuote = true;
        _dailyQuote =
            "Analizando tus respuestas y generando tu frase personalizada...";
      });

      final detectedMood = _analyzeMood();

      await _saveEvaluationData(detectedMood);
      await _generateAIMotivationalQuote();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Evaluación psicológica completada! ✅'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('❌ Error en _completeTest: $e');
      if (mounted) {
        setState(() {
          _isGeneratingQuote = false;
          _dailyQuote = "Error al procesar la evaluación. Intenta nuevamente.";
        });
      }
    } finally {
      _isSelecting = false;
    }
  }

  Future<void> _saveEvaluationData(String mood) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        print('⚠️ Usuario no autenticado');
        return;
      }

      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

      final evaluationData = {
        'detectedMood': mood,
        'responses': _responses,
        'createdAt': FieldValue.serverTimestamp(),
        'score': _calculateTotalScore(),
        'date': today,
        'aiQuote': _dailyQuote,
      };

      await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('evaluations')
          .add(evaluationData);

      await _firestore.collection('users').doc(user.uid).set({
        'lastMood': mood,
        'lastEvaluationDate': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      print('✅ Datos guardados exitosamente: $mood - Fecha: $today');
    } catch (e) {
      print('❌ Error guardando datos: $e');
      rethrow;
    }
  }

  double _calculateTotalScore() {
    try {
      double totalScore = 0;
      int responsesCount = 0;

      for (final step in _testSteps) {
        final responseValue = _responses[step['key']];
        if (responseValue != null) {
          final option = step['options'].firstWhere(
            (opt) => opt['value'] == responseValue,
            orElse: () => {'score': 3},
          );
          totalScore += (option['score'] as int).toDouble();
          responsesCount++;
        }
      }

      return responsesCount > 0 ? totalScore : 3.0;
    } catch (e) {
      print('❌ Error calculando score: $e');
      return 3.0;
    }
  }

  Future<void> _generateAIMotivationalQuote() async {
    try {
      final detectedMood = _analyzeMood();
      final aiQuote = await _geminiService.generateMotivationalQuote(
          _responses, detectedMood);

      if (mounted) {
        setState(() {
          _dailyQuote = aiQuote;
          _isGeneratingQuote = false;
        });
      }

      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
        final querySnapshot = await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('evaluations')
            .where('date', isEqualTo: today)
            .limit(1)
            .get();

        if (querySnapshot.docs.isNotEmpty) {
          await querySnapshot.docs.first.reference.update({'aiQuote': aiQuote});
        }
      }
    } catch (e) {
      print('❌ Error generando frase: $e');
      if (mounted) {
        setState(() {
          _dailyQuote = "Hoy es un buen día para cuidar de ti mismo 💖";
          _isGeneratingQuote = false;
        });
      }
    }
  }

  String _analyzeMood() {
    try {
      int completedResponses = 0;
      for (final response in _responses.values) {
        if (response != null) {
          completedResponses++;
        }
      }

      if (completedResponses < _testSteps.length * 0.8) {
        return 'moderado';
      }

      double totalScore = 0;
      int totalQuestions = _testSteps.length;

      for (final step in _testSteps) {
        final responseValue = _responses[step['key']];
        if (responseValue != null) {
          final option = step['options'].firstWhere(
            (opt) => opt['value'] == responseValue,
            orElse: () => {'score': 3},
          );
          totalScore += (option['score'] as int).toDouble();
        } else {
          totalScore += 3.0;
        }
      }

      final averageScore = totalScore / totalQuestions;

      if (averageScore >= 4.5) return 'muy_alto';
      if (averageScore >= 3.5) return 'alto';
      if (averageScore >= 2.5) return 'moderado';
      if (averageScore >= 1.5) return 'bajo';
      return 'muy_bajo';
    } catch (e) {
      print('❌ Error analizando estado de ánimo: $e');
      return 'moderado';
    }
  }

  void _resetTest() {
    if (_isSelecting) return;

    _isSelecting = true;

    try {
      setState(() {
        _currentStep = 0;
        _responses = {
          'satisfaction': null,
          'resilience': null,
          'self_perception': null,
          'emotional_management': null,
          'social_connection': null,
          'purpose': null,
          'self_care': null,
          'emotional_balance': null,
          'personal_growth': null,
          'wellbeing': null,
        };
        _testCompleted = false;
        _isGeneratingQuote = false;
        _dailyQuote =
            "Completa la evaluación psicológica para recibir tu frase personalizada";
      });
      _animationController.forward(from: 0.0);
    } finally {
      _isSelecting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final userName =
        user?.displayName ?? user?.email?.split('@').first ?? 'Usuario';

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: _buildAppBar(userName),
      body: _loadingEvaluation ? _buildLoading() : _buildBody(),
      bottomNavigationBar: _buildBottomNavBar(),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Verificando evaluaciones...'),
        ],
      ),
    );
  }

  AppBar _buildAppBar(String userName) {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 1,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Hola, $userName',
            style: const TextStyle(
              color: Colors.deepPurple,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            _getGreeting(),
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
      actions: [
        _buildProfileMenu(),
      ],
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return '¡Buenos días! 🌅';
    if (hour < 18) return '¡Buenas tardes! ☀️';
    return '¡Buenas noches! 🌙';
  }

  Widget _buildProfileMenu() {
    final user = FirebaseAuth.instance.currentUser;
    return PopupMenuButton<String>(
      icon: CircleAvatar(
        backgroundColor: Colors.deepPurple,
        backgroundImage:
            user?.photoURL != null ? NetworkImage(user!.photoURL!) : null,
        child: user?.photoURL == null
            ? const Icon(Icons.person, color: Colors.white, size: 20)
            : null,
      ),
      onSelected: (value) async {
        if (value == 'profile') {
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()));
        } else if (value == 'logout') {
          await _authService.logout();
          if (mounted) {
            Navigator.pushReplacementNamed(context, 'login');
          }
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: 'profile',
          child: Row(
            children: [
              Icon(Icons.person, size: 18, color: Colors.deepPurple),
              SizedBox(width: 8),
              Text('Mi Perfil'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'logout',
          child: Row(
            children: [
              Icon(Icons.logout, size: 18, color: Colors.red),
              SizedBox(width: 8),
              Text('Cerrar sesión'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBody() {
    switch (_selectedIndex) {
      case 0:
        return _buildEmocionesPage();
      case 1:
        return const NotasPage();
      case 2:
        return const EstadisticasPage();
      case 3:
        return const SpecialistsScreen();
      case 4:
        return const ChatBotPage();
      default:
        return _buildEmocionesPage();
    }
  }

  Widget _buildEmocionesPage() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildProgressHeader(),
          const SizedBox(height: 20),
          _buildDailyQuoteCard(),
          const SizedBox(height: 20),
          _buildTestSection(),
        ],
      ),
    );
  }

  Widget _buildProgressHeader() {
    final dayName = DateFormat('EEEE', 'es_ES').format(DateTime.now());

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.deepPurple.shade500, Colors.purple.shade400],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Evaluación Psicológica Diaria',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Hoy: $dayName',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 8),
                Text(
                  _testCompleted
                      ? 'Completado ✅'
                      : 'Pregunta ${_currentStep + 1} de ${_testSteps.length}',
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: _testCompleted
                      ? 1.0
                      : (_currentStep + 1) / _testSteps.length,
                  backgroundColor: Colors.white.withOpacity(0.3),
                  color: Colors.white,
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          const Icon(Icons.psychology_alt, color: Colors.white, size: 30),
        ],
      ),
    );
  }

  Widget _buildDailyQuoteCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _testCompleted ? Colors.amber.shade50 : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: _testCompleted ? Colors.amber : Colors.grey.shade300),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _isGeneratingQuote
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      Icons.lightbulb,
                      color: _testCompleted ? Colors.amber : Colors.grey,
                    ),
              const SizedBox(width: 8),
              Text(
                _testCompleted
                    ? '🌟 Tu Frase Terapéutica'
                    : '💡 Reflexión Psicológica',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: _testCompleted ? Colors.amber.shade800 : Colors.grey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _isGeneratingQuote
              ? const Column(
                  children: [
                    SizedBox(height: 10),
                    Text(
                      'Analizando tu perfil psicológico...',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                        fontStyle: FontStyle.italic,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                )
              : Text(
                  _dailyQuote,
                  style: TextStyle(
                    fontSize: _testCompleted ? 16 : 14,
                    color: _testCompleted
                        ? Colors.grey.shade800
                        : Colors.grey.shade600,
                    fontStyle:
                        _testCompleted ? FontStyle.normal : FontStyle.italic,
                  ),
                  textAlign: TextAlign.center,
                ),
        ],
      ),
    );
  }

  Widget _buildTestSection() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            _buildTestHeader(),
            const SizedBox(height: 20),
            if (!_testCompleted && _currentStep < _testSteps.length)
              _buildCurrentQuestion(),
            if (_testCompleted) _buildTestResults(),
          ],
        ),
      ),
    );
  }

  Widget _buildTestHeader() {
    return Row(
      children: [
        Icon(
          Icons.psychology_alt,
          color: _testCompleted ? Colors.green : Colors.deepPurple,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Evaluación de Bienestar Psicológico',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: _testCompleted ? Colors.green : Colors.deepPurple,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCurrentQuestion() {
    if (_currentStep >= _testSteps.length) {
      return const Text('Error: Paso no válido');
    }

    final step = _testSteps[_currentStep];
    return Column(
      children: [
        Text(
          step['question'],
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          step['subtitle'],
          style: const TextStyle(color: Colors.grey),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.1,
          ),
          itemCount: step['options'].length,
          itemBuilder: (context, index) {
            final option = step['options'][index];
            final isSelected = _responses[step['key']] == option['value'];
            return _EmotionOptionCard(
              emoji: option['emoji'],
              text: option['text'],
              color: option['color'],
              isSelected: isSelected,
              onTap: () => _selectOption(step['key'], option['value']),
              isSelecting: _isSelecting,
            );
          },
        ),
        const SizedBox(height: 20),
        Text(
          '${_currentStep + 1}/${_testSteps.length}',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.deepPurple,
          ),
        ),
      ],
    );
  }

  Widget _buildTestResults() {
    final mood = _analyzeMood();

    return Column(
      children: [
        const Text(
          '📊 Resultados de Hoy',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _getMoodColor(mood).withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Text(_getMoodEmoji(mood), style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Estado de Ánimo Detectado',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    Text(
                      _getMoodText(mood),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: _getMoodColor(mood),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          onPressed: _isSelecting ? null : _resetTest,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.deepPurple,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
          icon: const Icon(Icons.refresh),
          label: const Text('Realizar Nueva Evaluación'),
        ),
      ],
    );
  }

  String _getMoodEmoji(String mood) {
    switch (mood) {
      case 'muy_alto':
        return '🌟';
      case 'alto':
        return '😊';
      case 'moderado':
        return '😐';
      case 'bajo':
        return '😔';
      case 'muy_bajo':
        return '😞';
      default:
        return '😊';
    }
  }

  String _getMoodText(String mood) {
    switch (mood) {
      case 'muy_alto':
        return 'Excelente - Bienestar psicológico óptimo';
      case 'alto':
        return 'Alto - Buena salud mental';
      case 'moderado':
        return 'Moderado - Bienestar equilibrado';
      case 'bajo':
        return 'Bajo - Necesita atención y cuidado';
      case 'muy_bajo':
        return 'Muy bajo - Recomendable buscar apoyo';
      default:
        return 'No determinado';
    }
  }

  Color _getMoodColor(String mood) {
    switch (mood) {
      case 'muy_alto':
        return Colors.green;
      case 'alto':
        return Colors.lightGreen;
      case 'moderado':
        return Colors.amber;
      case 'bajo':
        return Colors.orange;
      case 'muy_bajo':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Widget _buildBottomNavBar() {
    return BottomNavigationBar(
      currentIndex: _selectedIndex,
      onTap: (index) => setState(() => _selectedIndex = index),
      selectedItemColor: Colors.deepPurple,
      unselectedItemColor: Colors.grey,
      type: BottomNavigationBarType.fixed,
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.psychology),
          label: 'Evaluación',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.book),
          label: 'Diario',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.analytics),
          label: 'Progreso',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.people),
          label: 'Especialistas',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.chat),
          label: 'Asistente',
        ),
      ],
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }
}

class _EmotionOptionCard extends StatelessWidget {
  final String emoji;
  final String text;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;
  final bool isSelecting;

  const _EmotionOptionCard({
    required this.emoji,
    required this.text,
    required this.color,
    required this.isSelected,
    required this.onTap,
    this.isSelecting = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isSelecting ? null : onTap,
      child: Opacity(
        opacity: isSelecting ? 0.6 : 1.0,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.2) : Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? color : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 24)),
              const SizedBox(height: 8),
              Text(
                text,
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                  color: isSelected ? color : Colors.grey.shade700,
                ),
                textAlign: TextAlign.center,
              ),
              if (isSelecting)
                const SizedBox(
                  height: 4,
                  child: LinearProgressIndicator(
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.grey),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class NotasPage extends StatelessWidget {
  const NotasPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const NotesScreen();
  }
}

class EstadisticasPage extends StatelessWidget {
  const EstadisticasPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const StatsScreen();
  }
}
