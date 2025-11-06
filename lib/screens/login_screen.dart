import 'package:flutter/material.dart';
import 'package:emotions/providers/login_form_provider.dart';
import 'package:emotions/widgets/login_design.dart';
import 'package:provider/provider.dart';
import 'package:emotions/services/auth_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LoginDesign(
      title: 'Bienvenido',
      subtitle: 'Inicia sesión para monitorear tu estado de animo',
      child: ChangeNotifierProvider(
        create: (context) => LoginFormProvider(),
        child: const _LoginForm(),
      ),
    );
  }
}

class _LoginForm extends StatelessWidget {
  const _LoginForm({super.key});

  @override
  Widget build(BuildContext context) {
    final loginForm = Provider.of<LoginFormProvider>(context);
    final authService = AuthService();

    return Form(
      key: loginForm.formkey,
      autovalidateMode: AutovalidateMode.disabled,
      child: Column(
        children: [
          AuthTextField(
            controller: TextEditingController(text: loginForm.email),
            label: 'Correo electrónico',
            prefixIcon: Icons.email_outlined,
            onChanged: (value) => loginForm.email = value,
            validator: (value) {
              if (value == null || value.isEmpty) return 'Ingresa tu correo';
              final pattern =
                  r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$';
              return RegExp(pattern).hasMatch(value) ? null : 'Correo inválido';
            },
          ),
          const SizedBox(height: 20),
          AuthTextField(
            controller: TextEditingController(text: loginForm.password),
            label: 'Contraseña',
            prefixIcon: Icons.lock_outline,
            obscureText: true,
            onChanged: (value) => loginForm.password = value,
            validator: (value) {
              if (value == null || value.isEmpty)
                return 'Ingresa tu contraseña';
              return value.length >= 6 ? null : 'Mínimo 6 caracteres';
            },
          ),
          const SizedBox(height: 30),
          AuthButton(
            text: 'Iniciar Sesión',
            icon: Icons.login,
            color: Colors.deepPurple,
            textColor: Colors.white,
            isLoading: loginForm.isLoading,
            onPressed: () async {
              FocusScope.of(context).unfocus();

              if (!loginForm.isValidForm()) {
                loginForm.formkey.currentState?.validate();
                return;
              }

              loginForm.isLoading = true;

              final user = await authService.loginUser(
                loginForm.email.trim(),
                loginForm.password.trim(),
              );

              loginForm.isLoading = false;

              if (user != null) {
                Navigator.pushReplacementNamed(context, 'home');
              }
            },
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: Divider(color: Colors.grey.shade300)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'O continúa con',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              ),
              Expanded(child: Divider(color: Colors.grey.shade300)),
            ],
          ),
          const SizedBox(height: 20),
          AuthButton(
            text: 'Google',
            icon: Icons.g_mobiledata,
            color: Colors.grey.shade50,
            textColor: Colors.black87,
            onPressed: () async {
              final user = await authService.signInWithGoogle();
              if (user != null) {
                final doc = await FirebaseFirestore.instance
                    .collection('users')
                    .doc(user.uid)
                    .get();
                if (!doc.exists) {
                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(user.uid)
                      .set({
                    'username': user.displayName ?? 'Usuario Google',
                    'email': user.email,
                    'createdAt': DateTime.now(),
                  });
                }
                Navigator.pushReplacementNamed(context, 'home');
              }
            },
          ),
          const SizedBox(height: 25),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '¿No tienes una cuenta? ',
                style: TextStyle(color: Colors.grey.shade600),
              ),
              GestureDetector(
                onTap: () => Navigator.pushNamed(context, 'register'),
                child: Text(
                  'Regístrate',
                  style: TextStyle(
                    color: Colors.deepPurple,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
