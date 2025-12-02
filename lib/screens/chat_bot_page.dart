import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:mindful/services/gemini_service.dart';

class ChatBotPage extends StatefulWidget {
  const ChatBotPage({super.key});

  @override
  State<ChatBotPage> createState() => _ChatBotPageState();
}

class _ChatBotPageState extends State<ChatBotPage> {
  final TextEditingController _controller = TextEditingController();
  final TextEditingController _editController = TextEditingController();
  final TextEditingController _titleEditController = TextEditingController();
  final GeminiService _geminiService = GeminiService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final User? _user = FirebaseAuth.instance.currentUser;

  final List<Map<String, dynamic>> _messages = [];
  bool _isLoading = false;
  String _currentChatId = '';
  int? _editingMessageIndex;
  final ScrollController _scrollController = ScrollController();
  List<Map<String, dynamic>> _chatList = [];
  bool _showChatList = false;
  String? _editingChatId;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _initializeChat();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initializeChat() async {
    if (_user == null) {
      _addWelcomeMessage();
      return;
    }

    try {
      await _loadChats();
      setState(() {
        _initialized = true;
      });
    } catch (e) {
      print('Error inicializando chat: $e');
      _addWelcomeMessage();
      setState(() {
        _initialized = true;
      });
    }
  }

  Future<void> _loadChats() async {
    if (_user == null) return;

    try {
      final chatsQuery = await _firestore
          .collection('users')
          .doc(_user!.uid)
          .collection('chats')
          .orderBy('lastUpdated', descending: true)
          .get();

      setState(() {
        _chatList = chatsQuery.docs.map((doc) {
          final data = doc.data();
          final messages = data['messages'] as List<dynamic>? ?? [];
          final lastMessage = messages.isNotEmpty ? messages.last : null;
          final createdAt = data['createdAt'] as Timestamp?;
          return {
            'id': doc.id,
            'title': data['title'] ?? 'Nueva conversación',
            'lastMessage':
                lastMessage != null ? lastMessage['text'] : 'Sin mensajes',
            'lastUpdated': data['lastUpdated'] ?? data['createdAt'],
            'createdAt': createdAt ?? Timestamp.now(),
            'messageCount': messages.length,
          };
        }).toList();
      });

      if (_chatList.isNotEmpty) {
        await _loadChat(_chatList.first['id']);
      } else {
        await _createNewChat();
      }
    } catch (e) {
      print('Error cargando chats: $e');
      await _createNewChat();
    }
  }

  Future<void> _loadChat(String chatId) async {
    try {
      final chatDoc = await _firestore
          .collection('users')
          .doc(_user!.uid)
          .collection('chats')
          .doc(chatId)
          .get();

      if (chatDoc.exists) {
        final messages = chatDoc.data()!['messages'] as List<dynamic>? ?? [];

        setState(() {
          _currentChatId = chatId;
          _messages.clear();
          for (var msg in messages) {
            _messages.add({
              'text': msg['text'],
              'isUser': msg['isUser'],
              'timestamp': DateTime.parse(msg['timestamp']),
              'id': msg['id'] ?? _generateMessageId(),
            });
          }
        });

        if (_messages.isEmpty) {
          _addWelcomeMessage();
        } else {
          _scrollToBottom();
        }
      } else {
        // Si el chat no existe, crear uno nuevo
        await _createNewChat();
      }
    } catch (e) {
      print('Error cargando chat: $e');
      await _createNewChat();
    }
  }

  Future<void> _createNewChat() async {
    if (_user == null) {
      _addWelcomeMessage();
      return;
    }

    try {
      final newChatRef = await _firestore
          .collection('users')
          .doc(_user!.uid)
          .collection('chats')
          .add({
        'title': 'Nueva conversación',
        'createdAt': Timestamp.now(),
        'lastUpdated': Timestamp.now(),
        'messages': [],
      });

      setState(() {
        _currentChatId = newChatRef.id;
        _messages.clear();
      });

      _addWelcomeMessage();

      // Recargar la lista de chats
      await _loadChats();
    } catch (e) {
      print('Error creando nuevo chat: $e');
      _addWelcomeMessage();
    }
  }

  Future<void> _updateChatTitle(String chatId, String newTitle) async {
    if (newTitle.trim().isEmpty) return;

    try {
      await _firestore
          .collection('users')
          .doc(_user!.uid)
          .collection('chats')
          .doc(chatId)
          .update({
        'title': newTitle.trim(),
        'lastUpdated': Timestamp.now(),
      });

      await _loadChats(); // Recargar lista
    } catch (e) {
      print('Error actualizando título: $e');
    }
  }

  Future<void> _deleteChat(String chatId) async {
    try {
      await _firestore
          .collection('users')
          .doc(_user!.uid)
          .collection('chats')
          .doc(chatId)
          .delete();

      // Recargar lista de chats
      await _loadChats();
    } catch (e) {
      print('Error eliminando chat: $e');
    }
  }

  String _generateMessageId() {
    return DateTime.now().millisecondsSinceEpoch.toString();
  }

  Future<void> _saveMessage(Map<String, dynamic> message) async {
    if (_user == null || _currentChatId.isEmpty) return;

    try {
      await _firestore
          .collection('users')
          .doc(_user!.uid)
          .collection('chats')
          .doc(_currentChatId)
          .update({
        'messages': FieldValue.arrayUnion([
          {
            'id': message['id'],
            'text': message['text'],
            'isUser': message['isUser'],
            'timestamp': (message['timestamp'] as DateTime).toIso8601String(),
          }
        ]),
        'lastUpdated': Timestamp.now(),
      });

      // Actualizar título del chat con el primer mensaje del usuario
      if (_messages.length == 1 && message['isUser'] == true) {
        final firstMessage = (message['text'] as String).length > 30
            ? '${(message['text'] as String).substring(0, 30)}...'
            : message['text'] as String;
        await _updateChatTitle(_currentChatId, firstMessage);
      }
    } catch (e) {
      print('Error guardando mensaje: $e');
    }
  }

  void _addWelcomeMessage() {
    final welcomeMessage = {
      'id': _generateMessageId(),
      'text':
          '¡Hola! Soy tu asistente de bienestar emocional. 💫\n\n¿Cómo te sientes hoy?',
      'isUser': false,
      'timestamp': DateTime.now(),
    };

    setState(() {
      _messages.add(welcomeMessage);
    });

    if (_user != null && _currentChatId.isNotEmpty) {
      _saveMessage(welcomeMessage);
    }
  }

  void _addBotMessage(String message) {
    final botMessage = {
      'id': _generateMessageId(),
      'text': message,
      'isUser': false,
      'timestamp': DateTime.now(),
    };

    setState(() {
      _messages.add(botMessage);
      _scrollToBottom();
    });

    _saveMessage(botMessage);
  }

  void _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    final userMessage = {
      'id': _generateMessageId(),
      'text': text,
      'isUser': true,
      'timestamp': DateTime.now(),
    };

    setState(() {
      _messages.add(userMessage);
      _isLoading = true;
      _scrollToBottom();
    });

    _controller.clear();

    if (_user != null) {
      _saveMessage(userMessage);
    }

    try {
      final response =
          await _geminiService.generateChatResponse(text, _messages);

      setState(() {
        _isLoading = false;
      });

      _addBotMessage(response);
    } catch (e) {
      print('Error en el chat: $e');
      setState(() {
        _isLoading = false;
      });

      _addBotMessage(
        'Entiendo que quieres compartir algo. ¿Puedes contarme más?',
      );
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _formatDate(Timestamp timestamp) {
    final date = timestamp.toDate();
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Hoy';
    } else if (difference.inDays == 1) {
      return 'Ayer';
    } else if (difference.inDays < 7) {
      return 'Hace ${difference.inDays} días';
    } else {
      return DateFormat('dd/MM/yyyy').format(date);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        title: GestureDetector(
          onTap: () {
            setState(() {
              _showChatList = !_showChatList;
            });
          },
          child: Row(
            children: [
              const CircleAvatar(
                radius: 16,
                backgroundColor: Colors.deepPurple,
                child: Icon(Icons.psychology, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _getCurrentChatTitle(),
                  style: const TextStyle(
                    color: Colors.deepPurple,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(Icons.arrow_drop_down, color: Colors.deepPurple),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Colors.deepPurple),
            onPressed: _createNewChat,
            tooltip: 'Nueva conversación',
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: _messages.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length + (_isLoading ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == _messages.length && _isLoading) {
                            return _buildTypingIndicator();
                          }

                          final message = _messages[index];
                          final isUser = message['isUser'] as bool;
                          final text = message['text'] as String;

                          return _buildMessageBubble(
                            text: text,
                            isUser: isUser,
                            index: index,
                          );
                        },
                      ),
              ),
              _buildInputArea(),
            ],
          ),
          if (_showChatList) _buildChatListOverlay(),
        ],
      ),
    );
  }

  String _getCurrentChatTitle() {
    if (_chatList.isEmpty) return 'Asistente Emocional';

    final currentChat = _chatList.firstWhere(
      (chat) => chat['id'] == _currentChatId,
      orElse: () => _chatList.isNotEmpty
          ? _chatList.first
          : {'title': 'Asistente Emocional'},
    );

    return currentChat['title'] as String;
  }

  Widget _buildChatListOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black54,
        child: Center(
          child: Container(
            width: MediaQuery.of(context).size.width * 0.9,
            height: MediaQuery.of(context).size.height * 0.7,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                const Text(
                  'Tus conversaciones',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.deepPurple,
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: _chatList.isEmpty
                      ? const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.chat, size: 50, color: Colors.grey),
                              SizedBox(height: 10),
                              Text(
                                'No hay conversaciones',
                                style: TextStyle(color: Colors.grey),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          itemCount: _chatList.length,
                          itemBuilder: (context, index) {
                            final chat = _chatList[index];
                            return _buildChatListItem(chat);
                          },
                        ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _createNewChat,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 50),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Nueva conversación'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChatListItem(Map<String, dynamic> chat) {
    final isCurrentChat = chat['id'] == _currentChatId;
    final createdAt = chat['createdAt'] as Timestamp;
    final messageCount = chat['messageCount'] as int;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      color: isCurrentChat ? Colors.deepPurple.withOpacity(0.1) : Colors.white,
      child: ListTile(
        leading: const Icon(Icons.chat, color: Colors.deepPurple),
        title: Text(
          chat['title'] as String,
          style: TextStyle(
            fontWeight: isCurrentChat ? FontWeight.bold : FontWeight.normal,
          ),
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              chat['lastMessage'] as String,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 2),
            Text(
              '${messageCount} mensajes • ${_formatDate(createdAt)}',
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit, size: 18),
              onPressed: () => _showEditTitleDialog(
                  chat['id'] as String, chat['title'] as String),
              color: Colors.blue,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 18),
              onPressed: () => _showDeleteChatDialog(
                  chat['id'] as String, chat['title'] as String),
              color: Colors.red,
            ),
          ],
        ),
        onTap: () {
          setState(() {
            _showChatList = false;
          });
          _loadChat(chat['id'] as String);
        },
      ),
    );
  }

  void _showEditTitleDialog(String chatId, String currentTitle) {
    _titleEditController.text = currentTitle;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Editar título'),
        content: TextField(
          controller: _titleEditController,
          decoration: const InputDecoration(
            hintText: 'Nuevo título',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              _updateChatTitle(chatId, _titleEditController.text);
              Navigator.pop(context);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  void _showDeleteChatDialog(String chatId, String chatTitle) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar conversación'),
        content: Text('¿Estás seguro de que quieres eliminar "$chatTitle"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              _deleteChat(chatId);
              Navigator.pop(context);
              setState(() {
                _showChatList = false;
              });
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.deepPurple,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.deepPurple.withOpacity(0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child:
                  const Icon(Icons.psychology, color: Colors.white, size: 40),
            ),
            const SizedBox(height: 20),
            const Text(
              'Asistente Emocional',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.deepPurple,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Inicia una nueva conversación para comenzar',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _createNewChat,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Nueva Conversación'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.deepPurple,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.psychology, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildTypingDot(0),
                  _buildTypingDot(1),
                  _buildTypingDot(2),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypingDot(int index) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: Colors.deepPurple.withOpacity(0.6),
        shape: BoxShape.circle,
      ),
    );
  }

  Widget _buildMessageBubble({
    required String text,
    required bool isUser,
    required int index,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.deepPurple,
                shape: BoxShape.circle,
              ),
              child:
                  const Icon(Icons.psychology, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 12),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.75,
              ),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isUser ? Colors.deepPurple : Colors.grey[50],
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: isUser
                      ? const Radius.circular(20)
                      : const Radius.circular(8),
                  bottomRight: isUser
                      ? const Radius.circular(8)
                      : const Radius.circular(20),
                ),
                border: Border.all(
                  color: isUser ? Colors.transparent : Colors.grey[300]!,
                ),
              ),
              child: Text(
                text,
                style: TextStyle(
                  color: isUser ? Colors.white : Colors.grey[800],
                  fontSize: 16,
                  height: 1.4,
                ),
              ),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 12),
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.grey[200],
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.person, color: Colors.grey[600], size: 18),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Colors.grey[300]!),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      maxLines: null,
                      decoration: const InputDecoration(
                        hintText: 'Escribe tu mensaje...',
                        border: InputBorder.none,
                        hintStyle: TextStyle(color: Colors.grey),
                      ),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            decoration: BoxDecoration(
              color: Colors.deepPurple,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.deepPurple.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: IconButton(
              onPressed: _isLoading ? null : _sendMessage,
              icon: _isLoading
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Icon(Icons.send, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}
