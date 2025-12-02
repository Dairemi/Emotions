import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart'; // ✅ AGREGAR ESTA IMPORTACIÓN
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'firebase_options.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/home_screen.dart';
import 'services/notification_service.dart';

// Background handler debe estar AL PRINCIPIO del archivo
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print("📨 Manejo de notificación en background: ${message.messageId}");
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // Inicializar Firebase
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Inicializar formato de fechas en español
    await initializeDateFormatting('es_ES', null);

    // Configurar Firebase Messaging
    await FirebaseMessaging.instance.setAutoInitEnabled(true);

    // Solicitar permisos
    NotificationSettings settings =
        await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    print('🔔 Permisos de notificación: ${settings.authorizationStatus}');

    // Inicializar notificaciones con manejo de taps
    await NotificationService.initialize(
      onNotificationTapped: _handleNotificationNavigation,
    );

    // Verificar configuración de Firebase
    final app = Firebase.app();
    print('✅ Firebase app: ${app.name}');

    // ✅ ESTA LÍNEA ESTABA CAUSANDO EL ERROR - CORREGIDA
    final auth = FirebaseAuth.instance;
    print(
        '✅ Firebase Auth configurado - Current user: ${auth.currentUser?.email ?? "No user"}');

    print('✅ Firebase y notificaciones inicializadas correctamente');
  } catch (e) {
    print('❌ Error inicializando la app: $e');
  }

  runApp(const MyApp());
}

// Función separada para manejar navegación desde notificaciones
void _handleNotificationNavigation(RemoteMessage message) {
  final data = message.data;
  final type = data['type'] ?? 'general';
  final screen = data['screen'] ?? 'home';

  print('📍 Navegando desde notificación:');
  print('   Tipo: $type');
  print('   Pantalla: $screen');
  print('   Datos completos: $data');

  // Aquí puedes agregar lógica de navegación específica
  // usando Navigator o un estado global
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Mindful App - Bienestar Emocional',
      initialRoute: 'login',
      routes: {
        'login': (_) => const LoginScreen(),
        'register': (_) => const RegisterScreen(),
        'home': (_) => const HomeScreen(),
      },
      theme: ThemeData(
        primarySwatch: Colors.deepPurple,
        scaffoldBackgroundColor: Colors.grey[50],
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Colors.deepPurple,
          elevation: 1,
          centerTitle: true,
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
    );
  }
}
