import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'notification_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  // Registro por correo
  Future<User?> registerUser(
    String email,
    String password,
    String username,
  ) async {
    try {
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      User? user = result.user;
      if (user != null) {
        // Obtener token FCM
        String? fcmToken = await NotificationService.getToken();

        await _db.collection('users').doc(user.uid).set({
          'username': username,
          'email': email,
          'fcmToken': fcmToken,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'lastLogin': FieldValue.serverTimestamp(),
          'notificationEnabled': true,
          'evaluationCount': 0,
          'noteCount': 0,
        });

        await user.updateDisplayName(username);

        // Suscribir a temas de notificaciones
        await _subscribeToNotificationTopics(user.uid);

        print('✅ Usuario registrado exitosamente: $email');
      }
      return user;
    } on FirebaseAuthException catch (e) {
      print('❌ Error en registro: ${e.code} - ${e.message}');
      return null;
    } catch (e) {
      print('❌ Error inesperado en registro: $e');
      return null;
    }
  }

  // Login por correo
  Future<User?> loginUser(String email, String password) async {
    try {
      UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      User? user = result.user;
      if (user != null) {
        // Actualizar token FCM y última conexión
        await _updateUserLoginData(user.uid);

        // Suscribir a temas de notificaciones
        await _subscribeToNotificationTopics(user.uid);

        print('✅ Usuario logueado exitosamente: $email');
      }

      return user;
    } on FirebaseAuthException catch (e) {
      print('❌ Error login: ${e.code} - ${e.message}');
      return null;
    } catch (e) {
      print('❌ Error inesperado en login: $e');
      return null;
    }
  }

  // Sign in with Google - CORREGIDO
  Future<User?> signInWithGoogle() async {
    try {
      User? user;

      if (kIsWeb) {
        // Para web
        final GoogleAuthProvider googleProvider = GoogleAuthProvider();
        googleProvider.addScope('email');
        googleProvider.addScope('profile');

        UserCredential userCredential =
            await _auth.signInWithPopup(googleProvider);
        user = userCredential.user;
      } else {
        // Para móvil
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

        if (googleUser == null) {
          print('❌ Usuario canceló el login con Google');
          return null;
        }

        final GoogleSignInAuthentication googleAuth =
            await googleUser.authentication;

        final AuthCredential credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        final UserCredential userCredential =
            await _auth.signInWithCredential(credential);
        user = userCredential.user;
      }

      if (user != null) {
        print('✅ Usuario de Google autenticado: ${user.uid}');
        await _handleGoogleUserRegistration(user);
      }

      return user;
    } on FirebaseAuthException catch (e) {
      print('❌ Error Firebase en Google SignIn: ${e.code} - ${e.message}');

      // Manejo específico de errores
      switch (e.code) {
        case 'account-exists-with-different-credential':
          print('⚠️ Ya existe una cuenta con el mismo email');
          break;
        case 'invalid-credential':
          print('⚠️ Credenciales inválidas');
          break;
        case 'operation-not-allowed':
          print('⚠️ Login con Google no habilitado');
          break;
        case 'user-disabled':
          print('⚠️ Usuario deshabilitado');
          break;
        case 'user-not-found':
          print('⚠️ Usuario no encontrado');
          break;
        case 'wrong-password':
          print('⚠️ Contraseña incorrecta');
          break;
        case 'invalid-verification-code':
          print('⚠️ Código de verificación inválido');
          break;
        case 'invalid-verification-id':
          print('⚠️ ID de verificación inválido');
          break;
        default:
          print('⚠️ Error desconocido: ${e.code}');
      }

      return null;
    } catch (e) {
      print('❌ Error inesperado en Google SignIn: $e');
      return null;
    }
  }

  Future<void> _handleGoogleUserRegistration(User user) async {
    try {
      final userDoc = await _db.collection('users').doc(user.uid).get();

      if (!userDoc.exists) {
        // Usuario nuevo - crear documento
        String? fcmToken = await NotificationService.getToken();

        final userData = {
          'username': user.displayName ?? 'Usuario Google',
          'email': user.email,
          'fcmToken': fcmToken,
          'photoURL': user.photoURL,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'lastLogin': FieldValue.serverTimestamp(),
          'notificationEnabled': true,
          'isGoogleUser': true,
          'evaluationCount': 0,
          'noteCount': 0,
        };

        await _db.collection('users').doc(user.uid).set(userData);
        print('✅ Nuevo usuario de Google registrado: ${user.email}');
      } else {
        // Usuario existente - actualizar último login
        await _updateUserLoginData(user.uid);
        print('✅ Usuario de Google existente: ${user.email}');
      }

      // Suscribir a temas de notificaciones
      await _subscribeToNotificationTopics(user.uid);
    } catch (e) {
      print('❌ Error manejando usuario de Google: $e');
    }
  }

  // RECUPERACIÓN DE CONTRASEÑA
  Future<String?> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());

      print('✅ Correo de recuperación enviado a: $email');
      return null; // Éxito - sin error
    } on FirebaseAuthException catch (e) {
      print(
          '❌ Error enviando correo de recuperación: ${e.code} - ${e.message}');

      // Traducir errores de Firebase a mensajes amigables
      switch (e.code) {
        case 'user-not-found':
          return 'No existe una cuenta con este correo electrónico';
        case 'invalid-email':
          return 'Dirección de correo electrónico inválida';
        case 'user-disabled':
          return 'Esta cuenta ha sido deshabilitada';
        default:
          return 'Error al enviar el correo de recuperación. Intenta nuevamente.';
      }
    } catch (e) {
      print('❌ Error inesperado en recuperación: $e');
      return 'Error inesperado. Por favor, intenta más tarde.';
    }
  }

  // Actualizar datos de login
  Future<void> _updateUserLoginData(String userId) async {
    try {
      String? fcmToken = await NotificationService.getToken();

      final updateData = {
        'updatedAt': FieldValue.serverTimestamp(),
        'lastLogin': FieldValue.serverTimestamp(),
        'fcmToken': fcmToken,
      };

      await _db.collection('users').doc(userId).update(updateData);
      print('✅ Datos de login actualizados para usuario: $userId');
    } catch (e) {
      print('❌ Error actualizando datos de login: $e');
    }
  }

  // Suscribir a temas de notificaciones
  Future<void> _subscribeToNotificationTopics(String userId) async {
    try {
      await NotificationService.subscribeToTopics();
      await NotificationService.subscribeToUserTopic(userId);
      print('✅ Usuario $userId suscrito a temas de notificación');
    } catch (e) {
      print('❌ Error suscribiendo a temas: $e');
    }
  }

  // Cancelar suscripciones a temas
  Future<void> _unsubscribeFromNotificationTopics(String userId) async {
    try {
      await NotificationService.unsubscribeFromTopic('all_users');
      await NotificationService.unsubscribeFromTopic('mental_health');
      await NotificationService.unsubscribeFromTopic('daily_reminders');
      await NotificationService.unsubscribeFromTopic('mindful_app');
      await NotificationService.unsubscribeFromTopic('user_$userId');

      print('✅ Usuario $userId desuscrito de temas de notificación');
    } catch (e) {
      print('❌ Error desuscribiendo de temas: $e');
    }
  }

  // ACTUALIZAR PERFIL
  Future<bool> updateUserProfile({
    required String displayName,
    String? photoURL,
  }) async {
    try {
      User? user = _auth.currentUser;
      if (user != null) {
        await user.updateDisplayName(displayName);
        if (photoURL != null) {
          await user.updatePhotoURL(photoURL);
        }

        await _db.collection('users').doc(user.uid).update({
          'username': displayName,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        return true;
      }
      return false;
    } catch (e) {
      print('❌ Error actualizando perfil: $e');
      return false;
    }
  }

  // CAMBIAR CONTRASEÑA
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      User? user = _auth.currentUser;
      if (user != null && user.email != null) {
        AuthCredential credential = EmailAuthProvider.credential(
          email: user.email!,
          password: currentPassword,
        );

        await user.reauthenticateWithCredential(credential);
        await user.updatePassword(newPassword);

        return true;
      }
      return false;
    } on FirebaseAuthException catch (e) {
      print('❌ Error cambiando contraseña: ${e.code} - ${e.message}');
      return false;
    } catch (e) {
      print('❌ Error inesperado cambiando contraseña: $e');
      return false;
    }
  }

  // ACTUALIZAR EMAIL
  Future<bool> updateEmail({
    required String newEmail,
    required String password,
  }) async {
    try {
      User? user = _auth.currentUser;
      if (user != null) {
        AuthCredential credential = EmailAuthProvider.credential(
          email: user.email!,
          password: password,
        );

        await user.reauthenticateWithCredential(credential);
        await user.updateEmail(newEmail);

        await _db.collection('users').doc(user.uid).update({
          'email': newEmail,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        return true;
      }
      return false;
    } on FirebaseAuthException catch (e) {
      print('❌ Error actualizando email: ${e.code} - ${e.message}');
      return false;
    } catch (e) {
      print('❌ Error inesperado actualizando email: $e');
      return false;
    }
  }

  // ELIMINAR CUENTA
  Future<bool> deleteAccount(String password) async {
    try {
      User? user = _auth.currentUser;
      if (user != null && user.email != null) {
        AuthCredential credential = EmailAuthProvider.credential(
          email: user.email!,
          password: password,
        );

        await user.reauthenticateWithCredential(credential);
        await _unsubscribeFromNotificationTopics(user.uid);
        await _db.collection('users').doc(user.uid).delete();
        await user.delete();

        return true;
      }
      return false;
    } on FirebaseAuthException catch (e) {
      print('❌ Error eliminando cuenta: ${e.code} - ${e.message}');
      return false;
    } catch (e) {
      print('❌ Error inesperado eliminando cuenta: $e');
      return false;
    }
  }

  // Obtener datos del usuario
  Future<Map<String, dynamic>?> getCurrentUserData() async {
    try {
      User? user = _auth.currentUser;
      if (user != null) {
        final doc = await _db.collection('users').doc(user.uid).get();
        return doc.data();
      }
      return null;
    } catch (e) {
      print('❌ Error obteniendo datos del usuario: $e');
      return null;
    }
  }

  // Verificar estado de notificaciones
  Future<bool> areNotificationsEnabled() async {
    try {
      User? user = _auth.currentUser;
      if (user != null) {
        final doc = await _db.collection('users').doc(user.uid).get();
        final data = doc.data();
        return data?['notificationEnabled'] ?? true;
      }
      return true;
    } catch (e) {
      print('❌ Error verificando estado de notificaciones: $e');
      return true;
    }
  }

  // Habilitar/deshabilitar notificaciones
  Future<bool> setNotificationsEnabled(bool enabled) async {
    try {
      User? user = _auth.currentUser;
      if (user != null) {
        await _db.collection('users').doc(user.uid).update({
          'notificationEnabled': enabled,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        if (enabled) {
          await _subscribeToNotificationTopics(user.uid);
        } else {
          await _unsubscribeFromNotificationTopics(user.uid);
        }

        return true;
      }
      return false;
    } catch (e) {
      print('❌ Error actualizando estado de notificaciones: $e');
      return false;
    }
  }

  // Logout
  Future<void> logout() async {
    try {
      User? user = _auth.currentUser;
      if (user != null) {
        await _unsubscribeFromNotificationTopics(user.uid);
      }

      await _auth.signOut();

      try {
        await _googleSignIn.signOut();
      } catch (_) {}

      print('✅ Sesión cerrada correctamente');
    } catch (e) {
      print('❌ Error cerrando sesión: $e');
      rethrow;
    }
  }

  // Obtener usuario actual
  User? get currentUser => _auth.currentUser;
}
