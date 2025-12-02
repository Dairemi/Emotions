import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:mindful/services/gemini_service.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GeminiService _geminiService = GeminiService();
  final TextEditingController _noteController = TextEditingController();
  bool _isLoading = false;
  String? _editingNoteId;
  List<Map<String, dynamic>> _recommendations = [];
  bool _loadingRecommendations = false;

  @override
  void initState() {
    super.initState();
    _loadLastMoodAndRecommendations();
  }

  Future<void> _loadLastMoodAndRecommendations() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      final lastMood = userDoc.data()?['lastMood'] as String?;

      if (lastMood != null && lastMood.isNotEmpty) {
        await _loadRecommendations(lastMood);
      }
    } catch (e) {
      print('❌ Error cargando último estado de ánimo: $e');
    }
  }

  Future<void> _loadRecommendations(String mood) async {
    setState(() {
      _loadingRecommendations = true;
    });

    try {
      final newRecommendations =
          await _geminiService.generatePersonalizedRecommendations(mood, 3);

      setState(() {
        _recommendations = newRecommendations;
        _loadingRecommendations = false;
      });
    } catch (e) {
      print('❌ Error cargando recomendaciones: $e');
      setState(() {
        _loadingRecommendations = false;
      });
    }
  }

  void _refreshRecommendations() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      final lastMood = userDoc.data()?['lastMood'] as String?;

      if (lastMood != null && lastMood.isNotEmpty) {
        await _loadRecommendations(lastMood);
      } else {
        await _loadRecommendations('moderado');
      }
    } catch (e) {
      print('❌ Error refrescando recomendaciones: $e');
    }
  }

  Future<void> _saveNote() async {
    if (_noteController.text.trim().isEmpty) return;

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final now = DateTime.now();
      final noteData = {
        'content': _noteController.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'date': DateFormat('yyyy-MM-dd').format(now),
        'time': DateFormat('HH:mm').format(now),
        'emotionalState': _analyzeNoteEmotion(_noteController.text),
      };

      if (_editingNoteId != null) {
        await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('notes')
            .doc(_editingNoteId)
            .update(noteData);
      } else {
        await _firestore
            .collection('users')
            .doc(user.uid)
            .collection('notes')
            .add(noteData);
      }

      _noteController.clear();
      _editingNoteId = null;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_editingNoteId != null
              ? 'Nota actualizada 📝'
              : 'Nota guardada exitosamente 📝'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error guardando nota: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _editNote(String noteId, String content) {
    setState(() {
      _editingNoteId = noteId;
      _noteController.text = content;
    });
  }

  void _cancelEdit() {
    setState(() {
      _editingNoteId = null;
      _noteController.clear();
    });
  }

  Future<void> _deleteNote(String noteId) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      await _firestore
          .collection('users')
          .doc(user.uid)
          .collection('notes')
          .doc(noteId)
          .delete();

      if (_editingNoteId == noteId) {
        _cancelEdit();
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nota eliminada 🗑️'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error eliminando nota: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _analyzeNoteEmotion(String text) {
    final positiveWords = [
      'feliz',
      'contento',
      'alegre',
      'genial',
      'maravilloso',
      'increíble',
      'agradecido',
      'emocionado'
    ];
    final negativeWords = [
      'triste',
      'enojado',
      'molesto',
      'frustrado',
      'preocupado',
      'ansioso',
      'estresado',
      'agotado'
    ];

    int positiveCount = 0;
    int negativeCount = 0;

    final lowerText = text.toLowerCase();

    for (final word in positiveWords) {
      if (lowerText.contains(word)) positiveCount++;
    }

    for (final word in negativeWords) {
      if (lowerText.contains(word)) negativeCount++;
    }

    if (positiveCount > negativeCount) return 'positivo';
    if (negativeCount > positiveCount) return 'negativo';
    return 'neutral';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('Diario Emocional 📖'),
        backgroundColor: Colors.white,
        elevation: 1,
        foregroundColor: Colors.deepPurple,
      ),
      body: SingleChildScrollView(
        // ✅ ENVOLVER TODO EN SingleChildScrollView
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Sección de escritura
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _editingNoteId != null ? 'Editar Nota' : 'Nueva Nota',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.deepPurple,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _noteController,
                      maxLines: 6,
                      decoration: InputDecoration(
                        hintText:
                            'Escribe tus pensamientos, emociones, reflexiones...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.all(16),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _isLoading ? null : _saveNote,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.deepPurple,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            icon: _isLoading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2))
                                : const Icon(Icons.save),
                            label: Text(
                                _isLoading ? 'Guardando...' : 'Guardar Nota'),
                          ),
                        ),
                        if (_editingNoteId != null) ...[
                          const SizedBox(width: 12),
                          ElevatedButton(
                            onPressed: _cancelEdit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.grey,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  vertical: 12, horizontal: 16),
                            ),
                            child: const Text('Cancelar'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Sección de recomendaciones IA
            _buildRecommendationsSection(),

            const SizedBox(height: 20),

            // Sección de notas anteriores
            _buildPreviousNotesSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildRecommendationsSection() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome,
                    color: Colors.deepPurple, size: 20),
                const SizedBox(width: 8),
                const Text(
                  'Recomendaciones para Ti',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.deepPurple,
                  ),
                ),
                const Spacer(),
                if (_recommendations.isNotEmpty)
                  IconButton(
                    onPressed: _refreshRecommendations,
                    icon: const Icon(Icons.refresh, size: 20),
                    tooltip: 'Nuevas recomendaciones',
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_loadingRecommendations)
              const Center(
                child: Column(
                  children: [
                    SizedBox(height: 20),
                    CircularProgressIndicator(),
                    SizedBox(height: 8),
                    Text(
                      'Generando recomendaciones...',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              )
            else if (_recommendations.isEmpty)
              const Center(
                child: Column(
                  children: [
                    Icon(Icons.psychology, size: 40, color: Colors.grey),
                    SizedBox(height: 8),
                    Text(
                      'Completa una evaluación para ver recomendaciones personalizadas',
                      style: TextStyle(color: Colors.grey),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
            else
              Column(
                children: _recommendations.map((recommendation) {
                  return _RecommendationCard(
                    icon: recommendation['icon'],
                    title: recommendation['title'],
                    description: recommendation['description'],
                    color: recommendation['color'],
                    category: recommendation['category'] ?? 'bienestar',
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviousNotesSection() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Center(child: Text('Inicia sesión para ver tus notas'));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Tus Notas Anteriores',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.deepPurple,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          // ✅ USAR SizedBox CON ALTURA FIJA EN VEZ DE Expanded
          height: 400, // Altura fija para el listview
          child: _buildNotesList(user),
        ),
      ],
    );
  }

  Widget _buildNotesList(User user) {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('users')
          .doc(user.uid)
          .collection('notes')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.note_add, size: 50, color: Colors.grey),
                SizedBox(height: 8),
                Text(
                  'Aún no tienes notas',
                  style: TextStyle(color: Colors.grey),
                ),
                SizedBox(height: 4),
                Text(
                  '¡Escribe tu primera nota!',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          );
        }

        final notes = snapshot.data!.docs;

        return ListView.builder(
          physics: const BouncingScrollPhysics(), // ✅ SCROLL SUAVE
          itemCount: notes.length,
          itemBuilder: (context, index) {
            final noteDoc = notes[index];
            final note = noteDoc.data() as Map<String, dynamic>;
            final content = note['content'] as String? ?? '';
            final date = note['date'] as String? ?? '';
            final time = note['time'] as String? ?? '';

            return Dismissible(
              key: Key(noteDoc.id),
              direction: DismissDirection.endToStart,
              background: Container(
                color: Colors.red,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                child: const Icon(Icons.delete, color: Colors.white),
              ),
              confirmDismiss: (direction) async {
                return await showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Eliminar Nota'),
                    content: const Text(
                        '¿Estás seguro de que quieres eliminar esta nota?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: const Text('Cancelar'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        child: const Text('Eliminar',
                            style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                );
              },
              onDismissed: (direction) {
                _deleteNote(noteDoc.id);
              },
              child: Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: _getEmotionColor(
                                  note['emotionalState'] ?? 'neutral'),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _getEmotionText(
                                  note['emotionalState'] ?? 'neutral'),
                              style: const TextStyle(
                                fontSize: 10,
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '$date • $time',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        content,
                        style: const TextStyle(fontSize: 14),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          IconButton(
                            onPressed: () => _editNote(noteDoc.id, content),
                            icon: const Icon(Icons.edit, size: 18),
                            color: Colors.blue,
                            tooltip: 'Editar nota',
                          ),
                          IconButton(
                            onPressed: () => _deleteNote(noteDoc.id),
                            icon: const Icon(Icons.delete, size: 18),
                            color: Colors.red,
                            tooltip: 'Eliminar nota',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Color _getEmotionColor(String emotion) {
    switch (emotion) {
      case 'positivo':
        return Colors.green;
      case 'negativo':
        return Colors.red;
      default:
        return Colors.blue;
    }
  }

  String _getEmotionText(String emotion) {
    switch (emotion) {
      case 'positivo':
        return '😊 Positivo';
      case 'negativo':
        return '😔 Negativo';
      default:
        return '😐 Neutral';
    }
  }
}

class _RecommendationCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final Color color;
  final String category;

  const _RecommendationCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
    required this.category,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    category,
                    style: TextStyle(
                      fontSize: 10,
                      color: color,
                      fontWeight: FontWeight.w500,
                    ),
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
