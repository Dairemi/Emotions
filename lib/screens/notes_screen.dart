import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:emotions/services/gemini_service.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});
  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final User? _user = FirebaseAuth.instance.currentUser;
  final GeminiService _geminiService = GeminiService();
  int _selectedIndex = 0;
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false, _isDeleting = false;
  late DateFormat _dateFormat, _timeFormat;

  // Variables para recomendaciones
  List<Map<String, dynamic>> _recommendations = [];
  bool _isGeneratingRecommendations = false;
  String _lastMood = '';
  DateTime _lastGeneratedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _checkUser();
    _dateFormat = DateFormat('EEEE, d MMMM y', 'es_ES');
    _timeFormat = DateFormat('HH:mm', 'es_ES');
    _loadDefaultRecommendations();
  }

  void _checkUser() {
    if (_user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error: Usuario no autenticado'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _loadDefaultRecommendations() {
    _recommendations = [
      {
        'icon': Icons.self_improvement,
        'title': 'Meditación Matutina',
        'description':
            'Dedica 5 minutos cada mañana a respirar profundamente y establecer tus intenciones del día.',
        'color': Colors.blue,
      },
      {
        'icon': Icons.nightlight_round,
        'title': 'Rutina de Sueño',
        'description':
            'Establece una hora fija para dormir y evita pantallas 1 hora antes de acostarte.',
        'color': Colors.purple,
      },
      {
        'icon': Icons.fitness_center,
        'title': 'Ejercicio Diario',
        'description':
            '30 minutos de actividad física moderada pueden mejorar significativamente tu estado de ánimo.',
        'color': Colors.green,
      },
    ];
  }

  Future<void> _generatePersonalizedRecommendations() async {
    setState(() {
      _isGeneratingRecommendations = true;
    });

    try {
      // Obtener el último estado de ánimo del usuario desde Firestore
      final userDoc =
          await _firestore.collection('users').doc(_user!.uid).get();
      final userData = userDoc.data();
      final lastMood = userData?['lastMood'] ?? 'moderado';

      print('📊 Estado de ánimo obtenido: $lastMood');

      // Generar recomendaciones personalizadas con Gemini
      final personalizedRecs =
          await _geminiService.generatePersonalizedRecommendations(lastMood);

      setState(() {
        _recommendations = personalizedRecs;
        _lastMood = lastMood;
        _lastGeneratedDate = DateTime.now();
        _isGeneratingRecommendations = false;
      });

      print('✅ Recomendaciones generadas: ${_recommendations.length}');
    } catch (e) {
      print('❌ Error generando recomendaciones: $e');
      setState(() {
        _isGeneratingRecommendations = false;
      });
      // Mantener las recomendaciones por defecto si hay error
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Column(
        children: [
          _buildHeader(),
          _buildDateSelector(),
          _buildTabBar(),
          Expanded(
            child: _selectedIndex == 0
                ? _buildDailyNotes()
                : _buildRecommendations(),
          ),
        ],
      ),
      floatingActionButton:
          _selectedIndex == 0 && !_isDeleting ? _buildAddNoteButton() : null,
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.deepPurple.shade500, Colors.purple.shade400],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _selectedIndex == 0 ? 'Diario Emocional' : 'Recomendaciones',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _selectedIndex == 0
                  ? 'Reflexiona sobre tu día y tus emociones'
                  : 'Tips personalizados para tu bienestar',
              style: TextStyle(
                color: Colors.white.withOpacity(0.9),
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      color: Colors.white,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            _dateFormat.format(_selectedDate),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.deepPurple,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.calendar_today, color: Colors.deepPurple),
            onPressed: _isDeleting ? null : _selectDate,
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: _TabButton(
              text: 'Mis Notas',
              isSelected: _selectedIndex == 0,
              onTap:
                  _isDeleting ? null : () => setState(() => _selectedIndex = 0),
            ),
          ),
          Expanded(
            child: _TabButton(
              text: 'Recomendaciones',
              isSelected: _selectedIndex == 1,
              onTap: () {
                if (_isDeleting) return;
                setState(() => _selectedIndex = 1);
                _generatePersonalizedRecommendations();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyNotes() {
    if (_user == null) return _buildErrorState('Usuario no autenticado');
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('users')
          .doc(_user!.uid)
          .collection('notes')
          .where('date', isEqualTo: _formatDate(_selectedDate))
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting)
          return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError)
          return _buildErrorState('Error: ${snapshot.error}');
        if (!snapshot.hasData) return _buildEmptyNotes();
        final notes = snapshot.data!.docs;
        if (notes.isEmpty && _isDeleting) return _buildDeletingState();
        if (notes.isEmpty) return _buildEmptyNotes();
        final sortedNotes = List<QueryDocumentSnapshot>.from(notes);
        sortedNotes.sort((a, b) {
          final aData = a.data() as Map<String, dynamic>,
              bData = b.data() as Map<String, dynamic>;
          final aTime = (aData['createdAt'] as Timestamp).toDate(),
              bTime = (bData['createdAt'] as Timestamp).toDate();
          return bTime.compareTo(aTime);
        });
        return _isDeleting
            ? _buildDeletingState()
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: sortedNotes.length,
                itemBuilder: (context, index) {
                  final note = sortedNotes[index],
                      data = note.data() as Map<String, dynamic>;
                  return _NoteCard(
                    title: data['title'] ?? '',
                    content: data['content'] ?? '',
                    time: _timeFormat.format(
                      (data['createdAt'] as Timestamp).toDate(),
                    ),
                    onEdit: () => _editNote(note),
                    onDelete: () => _deleteNote(note.id),
                  );
                },
              );
      },
    );
  }

  Widget _buildRecommendations() {
    if (_isGeneratingRecommendations) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 20),
            Text(
              'Generando recomendaciones personalizadas...',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Header de recomendaciones personalizadas
        Container(
          padding: const EdgeInsets.all(16),
          color: Colors.grey[50],
          child: Row(
            children: [
              Icon(Icons.psychology, color: Colors.deepPurple),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recomendaciones Personalizadas',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.deepPurple,
                        fontSize: 16,
                      ),
                    ),
                    if (_lastMood.isNotEmpty)
                      Text(
                        'Basado en tu evaluación: ${_getMoodText(_lastMood)}',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(Icons.refresh, color: Colors.deepPurple),
                onPressed: _generatePersonalizedRecommendations,
                tooltip: 'Actualizar recomendaciones',
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _recommendations.length,
            itemBuilder: (context, index) {
              final rec = _recommendations[index];
              return _RecommendationCard(
                icon: rec['icon'],
                title: rec['title'],
                description: rec['description'],
                color: rec['color'],
              );
            },
          ),
        ),
      ],
    );
  }

  String _getMoodText(String mood) {
    switch (mood) {
      case 'muy_alto':
        return 'Excelente estado';
      case 'alto':
        return 'Buen estado';
      case 'moderado':
        return 'Estado equilibrado';
      case 'bajo':
        return 'Necesita cuidado';
      case 'muy_bajo':
        return 'Requiere atención';
      default:
        return 'Estado moderado';
    }
  }

  Widget _buildEmptyNotes() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.note_add, size: 80, color: Colors.grey.shade400),
          const SizedBox(height: 20),
          Text(
            'No hay notas para este día',
            style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 10),
          Text(
            'Toca el botón + para agregar una nota',
            style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildDeletingState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 20),
          Text(
            'Eliminando nota...',
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 80, color: Colors.red.shade400),
          const SizedBox(height: 20),
          Text(
            message,
            style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => setState(() {}),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepPurple,
              foregroundColor: Colors.white,
            ),
            child: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }

  Widget _buildAddNoteButton() {
    return FloatingActionButton(
      onPressed: _showAddNoteDialog,
      backgroundColor: Colors.deepPurple,
      child: const Icon(Icons.add, color: Colors.white),
    );
  }

  void _showAddNoteDialog() {
    _titleController.clear();
    _noteController.clear();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nueva Nota del Día'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Título (opcional)',
                  border: OutlineInputBorder(),
                  hintText: 'Ej: Día productivo, Momento difícil...',
                ),
                maxLength: 50,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _noteController,
                decoration: const InputDecoration(
                  labelText: '¿Cómo fue tu día?',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                  hintText: 'Describe tus emociones, logros, desafíos...',
                ),
                maxLines: 5,
                maxLength: 1000,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: _saveNote,
            style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple),
            child: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  Future<void> _saveNote() async {
    if (_user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error: Usuario no autenticado'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (_noteController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor escribe algo sobre tu día'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    setState(() => _isLoading = true);
    try {
      await _firestore
          .collection('users')
          .doc(_user!.uid)
          .collection('notes')
          .add({
        'title': _titleController.text.trim(),
        'content': _noteController.text.trim(),
        'date': _formatDate(_selectedDate),
        'createdAt': Timestamp.now(),
        'updatedAt': Timestamp.now(),
      });
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nota guardada correctamente ✅'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al guardar: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _editNote(QueryDocumentSnapshot note) {
    if (_isDeleting) return;
    final data = note.data() as Map<String, dynamic>;
    _titleController.text = data['title'] ?? '';
    _noteController.text = data['content'] ?? '';
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Editar Nota'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Título (opcional)',
                  border: OutlineInputBorder(),
                ),
                maxLength: 50,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _noteController,
                decoration: const InputDecoration(
                  labelText: 'Contenido',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
                maxLines: 5,
                maxLength: 1000,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => _updateNote(note.id),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple),
            child: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Actualizar'),
          ),
        ],
      ),
    );
  }

  Future<void> _updateNote(String noteId) async {
    if (_user == null) return;
    setState(() => _isLoading = true);
    try {
      await _firestore
          .collection('users')
          .doc(_user!.uid)
          .collection('notes')
          .doc(noteId)
          .update({
        'title': _titleController.text.trim(),
        'content': _noteController.text.trim(),
        'updatedAt': Timestamp.now(),
      });
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nota actualizada correctamente ✅'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al actualizar: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteNote(String noteId) async {
    if (_user == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar Nota'),
        content: const Text(
          '¿Estás seguro de que quieres eliminar esta nota? Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _isDeleting = true);
    try {
      await _firestore
          .collection('users')
          .doc(_user!.uid)
          .collection('notes')
          .doc(noteId)
          .delete();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nota eliminada correctamente'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al eliminar: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      await Future.delayed(const Duration(milliseconds: 500));
      setState(() => _isDeleting = false);
    }
  }

  void _selectDate() async {
    if (_isDeleting) return;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: Colors.deepPurple,
            onPrimary: Colors.white,
            onSurface: Colors.black,
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(foregroundColor: Colors.deepPurple),
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null && picked != _selectedDate)
      setState(() => _selectedDate = picked);
  }

  String _formatDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    super.dispose();
  }
}

class _TabButton extends StatelessWidget {
  final String text;
  final bool isSelected;
  final VoidCallback? onTap;
  const _TabButton({required this.text, required this.isSelected, this.onTap});
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isSelected ? Colors.deepPurple : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: isSelected
                ? Colors.deepPurple
                : (onTap == null ? Colors.grey.shade400 : Colors.grey),
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  final String title, content, time;
  final VoidCallback onEdit, onDelete;
  const _NoteCard({
    required this.title,
    required this.content,
    required this.time,
    required this.onEdit,
    required this.onDelete,
  });
  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title.isNotEmpty) ...[
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.deepPurple,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Text(
              content,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  time,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit, size: 18),
                      onPressed: onEdit,
                      color: Colors.blue,
                      tooltip: 'Editar nota',
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, size: 18),
                      onPressed: onDelete,
                      color: Colors.red,
                      tooltip: 'Eliminar nota',
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  final IconData icon;
  final String title, description;
  final Color color;
  const _RecommendationCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
  });
  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade700,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
