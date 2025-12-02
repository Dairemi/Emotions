import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_core/firebase_core.dart'; // ✅ AGREGAR ESTA IMPORTACIÓN

class NotificationService {
  static final FirebaseMessaging _firebaseMessaging =
      FirebaseMessaging.instance;
  static Function(RemoteMessage)? onNotificationTap;

  // Inicializar notificaciones
  static Future<void> initialize(
      {Function(RemoteMessage)? onNotificationTapped}) async {
    try {
      if (onNotificationTapped != null) {
        onNotificationTap = onNotificationTapped;
      }

      // Solicitar permisos
      NotificationSettings settings =
          await _firebaseMessaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      print('🔔 Permisos de notificación: ${settings.authorizationStatus}');

      // Obtener token FCM
      String? token = await _firebaseMessaging.getToken();
      print('🔔 Token FCM: $token');

      // Configurar manejadores de mensajes
      _setupMessageHandlers();

      // Suscribir a temas generales
      await subscribeToTopics();

      print('✅ Notificaciones inicializadas correctamente');
    } catch (e) {
      print('❌ Error inicializando notificaciones: $e');
    }
  }

  static void _setupMessageHandlers() {
    // Mensajes en primer plano
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('📱 Notificación recibida en primer plano');
      print('Título: ${message.notification?.title}');
      print('Cuerpo: ${message.notification?.body}');
      print('Datos: ${message.data}');

      _showInAppNotification(message);
    });

    // Cuando se toca la notificación y la app está en background/terminada
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print('🚀 App abierta desde notificación en background');
      _handleNotificationTap(message);
    });

    // Configurar background handler
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  }

  // Manejador para background (debe ser estático)
  @pragma('vm:entry-point')
  static Future<void> _firebaseMessagingBackgroundHandler(
      RemoteMessage message) async {
    await Firebase.initializeApp();
    print('📨 Handling background message: ${message.messageId}');
    print('Datos en background: ${message.data}');
  }

  static void _showInAppNotification(RemoteMessage message) {
    final title = message.notification?.title ?? 'Nueva notificación';
    final body = message.notification?.body ?? '';

    print('💫 Mostrando en app: $title - $body');
  }

  static void _handleNotificationTap(RemoteMessage message) {
    print('📍 Notificación tocada, manejando navegación...');

    if (onNotificationTap != null) {
      onNotificationTap!(message);
    }

    final data = message.data;
    final type = data['type'] ?? 'general';
    final screen = data['screen'] ?? 'home';

    print('📊 Tipo de notificación: $type');
    print('🖥️ Pantalla destino: $screen');
  }

  // Suscribirse a temas
  static Future<void> subscribeToTopics() async {
    try {
      await _firebaseMessaging.subscribeToTopic('all_users');
      await _firebaseMessaging.subscribeToTopic('mental_health');
      await _firebaseMessaging.subscribeToTopic('daily_reminders');
      await _firebaseMessaging.subscribeToTopic('mindful_app');
      print('✅ Suscrito a temas de notificación');
    } catch (e) {
      print('❌ Error suscribiendo a temas: $e');
    }
  }

  // Suscribirse a tema específico de usuario
  static Future<void> subscribeToUserTopic(String userId) async {
    try {
      await _firebaseMessaging.subscribeToTopic('user_$userId');
      print('✅ Suscrito a tema del usuario: user_$userId');
    } catch (e) {
      print('❌ Error suscribiendo a tema de usuario: $e');
    }
  }

  // Cancelar suscripción
  static Future<void> unsubscribeFromTopic(String topic) async {
    try {
      await _firebaseMessaging.unsubscribeFromTopic(topic);
      print('✅ Desuscrito del tema: $topic');
    } catch (e) {
      print('❌ Error desuscribiendo del tema: $e');
    }
  }

  // Obtener token actual
  static Future<String?> getToken() async {
    try {
      String? token = await _firebaseMessaging.getToken();
      print('🔔 Token FCM obtenido: ${token != null ? '✓' : 'null'}');
      return token;
    } catch (e) {
      print('❌ Error obteniendo token: $e');
      return null;
    }
  }

  // Manejar token refresh
  static void setupTokenRefresh() {
    _firebaseMessaging.onTokenRefresh.listen((newToken) {
      print('🔄 Token FCM actualizado: $newToken');
    });
  }

  // Limpiar todas las suscripciones (para logout)
  static Future<void> cleanup() async {
    try {
      await unsubscribeFromTopic('all_users');
      await unsubscribeFromTopic('mental_health');
      await unsubscribeFromTopic('daily_reminders');
      await unsubscribeFromTopic('mindful_app');
      print('✅ Suscripciones limpiadas');
    } catch (e) {
      print('❌ Error limpiando suscripciones: $e');
    }
  }
}
