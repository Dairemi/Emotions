import 'package:flutter/material.dart';
import 'package:mindful/providers/login_form_provider.dart';
import 'package:mindful/widgets/login_design.dart';
import 'package:mindful/widgets/forgot_password_dialog.dart';
import 'package:provider/provider.dart';
import 'package:mindful/services/auth_service.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LoginDesign(
      title: 'Mindful',
      subtitle: 'Tu compañero para el bienestar emocional diario',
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

          // BOTÓN DE OLVIDÉ MI CONTRASEÑA
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => const ForgotPasswordDialog(),
                );
              },
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                '¿Olvidaste tu contraseña?',
                style: TextStyle(
                  color: const Color(0xFF7E57C2),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),

          const SizedBox(height: 30),
          AuthButton(
            text: 'Iniciar Sesión',
            icon: Icons.login_rounded,
            color: const Color(0xFF7E57C2),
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
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Credenciales incorrectas'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
          ),
          const SizedBox(height: 25),
          Row(
            children: [
              Expanded(child: Divider(color: Colors.grey.shade300)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'o',
                  style: TextStyle(
                    color: Colors.grey.shade500,
                    fontSize: 14,
                  ),
                ),
              ),
              Expanded(child: Divider(color: Colors.grey.shade300)),
            ],
          ),
          const SizedBox(height: 25),
          AuthButton(
            text: 'Continuar con Google',
            icon: Icons.g_mobiledata,
            color: Colors.white,
            textColor: Colors.black87,
            isSecondary: true,
            onPressed: () async {
              try {
                final user = await authService.signInWithGoogle();
                if (user != null && context.mounted) {
                  Navigator.pushReplacementNamed(context, 'home');
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
          ),
          const SizedBox(height: 30),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '¿Primera vez aquí? ',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 14,
                ),
              ),
              GestureDetector(
                onTap: () => Navigator.pushNamed(context, 'register'),
                child: const Text(
                  'Crear cuenta',
                  style: TextStyle(
                    color: Color(0xFF7E57C2),
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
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
