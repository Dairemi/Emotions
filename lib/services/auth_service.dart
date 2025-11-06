import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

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
        await _db.collection('users').doc(user.uid).set({
          'username': username,
          'email': email,
          'createdAt': DateTime.now(),
          'updatedAt': DateTime.now(),
        });

        // Actualizar displayName en Firebase Auth
        await user.updateDisplayName(username);
      }
      return user;
    } on FirebaseAuthException catch (e) {
      print('❌ Error en registro: ${e.code}');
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
      return result.user;
    } on FirebaseAuthException catch (e) {
      print('❌ Error login: ${e.code}');
      return null;
    }
  }

  // Sign in with Google (web & mobile)
  Future<User?> signInWithGoogle() async {
    try {
      if (kIsWeb) {
        final GoogleAuthProvider googleProvider = GoogleAuthProvider();
        UserCredential userCredential = await _auth.signInWithPopup(
          googleProvider,
        );
        return userCredential.user;
      } else {
        final GoogleSignIn googleSignIn = GoogleSignIn();
        final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
        if (googleUser == null) return null;
        final GoogleSignInAuthentication googleAuth =
            await googleUser.authentication;
        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );
        final UserCredential userCredential = await _auth.signInWithCredential(
          credential,
        );
        return userCredential.user;
      }
    } catch (e) {
      print('❌ Error Google SignIn: $e');
      return null;
    }
  }

  // ✅ ACTUALIZAR PERFIL DEL USUARIO
  Future<bool> updateUserProfile({
    required String displayName,
    String? photoURL,
  }) async {
    try {
      User? user = _auth.currentUser;
      if (user != null) {
        // Actualizar en Firebase Auth
        await user.updateDisplayName(displayName);
        if (photoURL != null) {
          await user.updatePhotoURL(photoURL);
        }

        // Actualizar en Firestore
        await _db.collection('users').doc(user.uid).update({
          'username': displayName,
          'updatedAt': DateTime.now(),
        });

        return true;
      }
      return false;
    } catch (e) {
      print('❌ Error actualizando perfil: $e');
      return false;
    }
  }

  // ✅ CAMBIAR CONTRASEÑA
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      User? user = _auth.currentUser;
      if (user != null && user.email != null) {
        // Reautenticar al usuario
        AuthCredential credential = EmailAuthProvider.credential(
          email: user.email!,
          password: currentPassword,
        );

        await user.reauthenticateWithCredential(credential);

        // Cambiar contraseña
        await user.updatePassword(newPassword);

        return true;
      }
      return false;
    } on FirebaseAuthException catch (e) {
      print('❌ Error cambiando contraseña: ${e.code}');
      return false;
    } catch (e) {
      print('❌ Error cambiando contraseña: $e');
      return false;
    }
  }

  // ✅ ACTUALIZAR EMAIL
  Future<bool> updateEmail({
    required String newEmail,
    required String password,
  }) async {
    try {
      User? user = _auth.currentUser;
      if (user != null) {
        // Reautenticar al usuario
        AuthCredential credential = EmailAuthProvider.credential(
          email: user.email!,
          password: password,
        );

        await user.reauthenticateWithCredential(credential);

        // Actualizar email
        await user.updateEmail(newEmail);

        // Actualizar en Firestore
        await _db.collection('users').doc(user.uid).update({
          'email': newEmail,
          'updatedAt': DateTime.now(),
        });

        return true;
      }
      return false;
    } on FirebaseAuthException catch (e) {
      print('❌ Error actualizando email: ${e.code}');
      return false;
    } catch (e) {
      print('❌ Error actualizando email: $e');
      return false;
    }
  }

  // ✅ ELIMINAR CUENTA
  Future<bool> deleteAccount(String password) async {
    try {
      User? user = _auth.currentUser;
      if (user != null && user.email != null) {
        // Reautenticar al usuario
        AuthCredential credential = EmailAuthProvider.credential(
          email: user.email!,
          password: password,
        );

        await user.reauthenticateWithCredential(credential);

        // Eliminar de Firestore
        await _db.collection('users').doc(user.uid).delete();

        // Eliminar cuenta de Auth
        await user.delete();

        return true;
      }
      return false;
    } on FirebaseAuthException catch (e) {
      print('❌ Error eliminando cuenta: ${e.code}');
      return false;
    } catch (e) {
      print('❌ Error eliminando cuenta: $e');
      return false;
    }
  }

  Future<void> logout() async {
    await _auth.signOut();
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
  }
}
