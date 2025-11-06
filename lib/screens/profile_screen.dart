import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:emotions/widgets/profile_design.dart';
import 'package:emotions/services/auth_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthService _authService = AuthService();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _currentPasswordController =
      TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  void _loadUserData() {
    final user = FirebaseAuth.instance.currentUser;
    _nameController.text = user?.displayName ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return ProfileDesign(
      userName: user?.displayName ?? 'Usuario',
      userEmail: user?.email ?? 'No especificado',
      userPhoto: user?.photoURL,
      onChangeUsername: () {
        _showChangeUsernameDialog(context);
      },
      onSecurity: () {
        _showSecuritySettings(context);
      },
      onNotifications: () {
        _showNotificationSettings(context);
      },
      onHelp: () {
        _showHelpDialog(context);
      },
      onLogout: () async {
        _showLogoutConfirmation(context);
      },
    );
  }

  void _showChangeUsernameDialog(BuildContext context) {
    final currentName = FirebaseAuth.instance.currentUser?.displayName ?? '';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cambiar Nombre de Usuario'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Ingresa tu nuevo nombre de usuario:',
              style: TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 15),
            TextFormField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Nombre de usuario',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.person),
                hintText: currentName,
              ),
              maxLength: 30,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newName = _nameController.text.trim();

              if (newName.isEmpty) {
                _showErrorSnackbar('El nombre no puede estar vacío');
                return;
              }

              if (newName.length < 2) {
                _showErrorSnackbar(
                  'El nombre debe tener al menos 2 caracteres',
                );
                return;
              }

              if (newName == currentName) {
                _showErrorSnackbar('El nuevo nombre es igual al actual');
                return;
              }

              // Cerrar el diálogo actual inmediatamente
              Navigator.pop(context);

              // Mostrar confirmación
              _showUsernameConfirmation(context, newName);
            },
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
  }

  void _showUsernameConfirmation(BuildContext context, String newName) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('¿Estás seguro?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.person_outline, size: 50, color: Colors.blue),
              const SizedBox(height: 15),
              Text(
                'Vas a cambiar tu nombre de usuario a:',
                style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 10),
              Text(
                '"$newName"',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.deepPurple,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 15),
              const Text(
                'Este cambio se verá reflejado en toda la aplicación.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context); // Cerrar confirmación
                // Volver a abrir el diálogo de cambio de nombre
                Future.delayed(Duration.zero, () {
                  _showChangeUsernameDialog(context);
                });
              },
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () async {
                // Guardar el contexto actual antes de operaciones async
                final dialogContext = context;

                // Mostrar loading
                _showLoadingDialog(dialogContext, 'Actualizando nombre...');

                bool success = await _authService.updateUserProfile(
                  displayName: newName,
                );

                // Cerrar loading usando el contexto guardado
                if (Navigator.canPop(dialogContext)) {
                  Navigator.pop(dialogContext);
                }

                // Cerrar el diálogo de confirmación
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                }

                if (success) {
                  _showSuccessSnackbar(
                    'Nombre de usuario actualizado correctamente',
                  );
                  // Forzar rebuild del widget para mostrar el cambio inmediatamente
                  setState(() {});
                } else {
                  _showErrorSnackbar(
                    'Error al actualizar el nombre de usuario',
                  );
                  // Volver a abrir el diálogo en caso de error
                  Future.delayed(Duration.zero, () {
                    _showChangeUsernameDialog(context);
                  });
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
              ),
              child: const Text('Sí, Cambiar'),
            ),
          ],
        );
      },
    );
  }

  void _showSecuritySettings(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Seguridad'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _SecurityOption(
              icon: Icons.lock_outline,
              title: 'Cambiar contraseña',
              subtitle: 'Actualiza tu contraseña de acceso',
              onTap: () {
                Navigator.pop(context);
                _showChangePasswordDialog(context);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  void _showChangePasswordDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cambiar Contraseña'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Ingresa tu información para cambiar la contraseña:',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 15),
              TextFormField(
                controller: _currentPasswordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Contraseña actual',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _newPasswordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Nueva contraseña',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock_outline),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _confirmPasswordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirmar nueva contraseña',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock_reset),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'La contraseña debe tener al menos 6 caracteres',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              _clearPasswordFields();
              Navigator.pop(context);
            },
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              final currentPassword = _currentPasswordController.text;
              final newPassword = _newPasswordController.text;
              final confirmPassword = _confirmPasswordController.text;

              if (currentPassword.isEmpty ||
                  newPassword.isEmpty ||
                  confirmPassword.isEmpty) {
                _showErrorSnackbar('Todos los campos son obligatorios');
                return;
              }

              if (newPassword.length < 6) {
                _showErrorSnackbar(
                  'La nueva contraseña debe tener al menos 6 caracteres',
                );
                return;
              }

              if (newPassword != confirmPassword) {
                _showErrorSnackbar('Las contraseñas no coinciden');
                return;
              }

              // Cerrar diálogo actual inmediatamente
              Navigator.pop(context);

              // Mostrar confirmación
              _showPasswordConfirmation(context, currentPassword, newPassword);
            },
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
  }

  void _showPasswordConfirmation(
    BuildContext context,
    String currentPassword,
    String newPassword,
  ) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('¿Estás seguro?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.security, size: 50, color: Colors.orange),
              const SizedBox(height: 15),
              const Text(
                'Vas a cambiar tu contraseña.',
                style: TextStyle(fontSize: 14),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                'Serás redirigido al login para iniciar sesión con tu nueva contraseña.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 15),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.orange, size: 16),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Asegúrate de recordar tu nueva contraseña.',
                        style: TextStyle(fontSize: 11, color: Colors.orange),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context); // Cerrar confirmación
                // Volver a abrir el diálogo de cambio de contraseña
                Future.delayed(Duration.zero, () {
                  _showChangePasswordDialog(context);
                });
              },
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () async {
                // Guardar el contexto actual antes de operaciones async
                final dialogContext = context;

                // Mostrar loading
                _showLoadingDialog(dialogContext, 'Cambiando contraseña...');

                bool success = await _authService.changePassword(
                  currentPassword: currentPassword,
                  newPassword: newPassword,
                );

                // Cerrar loading usando el contexto guardado
                if (Navigator.canPop(dialogContext)) {
                  Navigator.pop(dialogContext);
                }

                // Cerrar el diálogo de confirmación
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                }

                if (success) {
                  _showSuccessSnackbar('Contraseña actualizada correctamente');
                  _clearPasswordFields();

                  // Redirigir al login después de un breve delay
                  await Future.delayed(const Duration(seconds: 2));
                  await _authService.logout();
                  if (mounted) {
                    Navigator.pushReplacementNamed(context, 'login');
                  }
                } else {
                  _showErrorSnackbar(
                    'Error al cambiar contraseña. Verifica tu contraseña actual.',
                  );
                  // Volver a abrir el diálogo en caso de error
                  Future.delayed(Duration.zero, () {
                    _showChangePasswordDialog(context);
                  });
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              child: const Text('Sí, Cambiar'),
            ),
          ],
        );
      },
    );
  }

  void _showLoadingDialog(BuildContext context, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 20),
            Text(message),
          ],
        ),
      ),
    );
  }

  void _showLogoutConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cerrar Sesión'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.logout, size: 50, color: Colors.red),
            const SizedBox(height: 15),
            const Text(
              '¿Estás seguro de que quieres cerrar sesión?',
              style: TextStyle(fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              'Podrás iniciar sesión nuevamente cuando quieras.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _authService.logout();
              if (mounted) {
                Navigator.pushReplacementNamed(context, 'login');
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Sí, Cerrar Sesión'),
          ),
        ],
      ),
    );
  }

  void _showNotificationSettings(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Notificaciones'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _NotificationOption(
              title: 'Recordatorios diarios',
              subtitle: 'Recibe recordatorios para tu test emocional',
              value: true,
              onChanged: (value) {
                _showSuccessSnackbar(
                  value
                      ? 'Recordatorios activados'
                      : 'Recordatorios desactivados',
                );
              },
            ),
            _NotificationOption(
              title: 'Consejos semanales',
              subtitle: 'Tips de bienestar cada semana',
              value: false,
              onChanged: (value) {
                _showSuccessSnackbar(
                  value ? 'Consejos activados' : 'Consejos desactivados',
                );
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Centro de Ayuda'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _HelpOption(
              icon: Icons.help_outline,
              title: 'Preguntas frecuentes',
              onTap: () {
                Navigator.pop(context);
                _showSuccessSnackbar('Abriendo preguntas frecuentes');
              },
            ),
            _HelpOption(
              icon: Icons.email_outlined,
              title: 'Contactar soporte',
              onTap: () {
                Navigator.pop(context);
                _showSuccessSnackbar('Abriendo formulario de contacto');
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  void _clearPasswordFields() {
    _currentPasswordController.clear();
    _newPasswordController.clear();
    _confirmPasswordController.clear();
  }

  void _showSuccessSnackbar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ $message'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showErrorSnackbar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ $message'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

class _SecurityOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SecurityOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: Colors.deepPurple),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.arrow_forward_ios, size: 16),
      onTap: onTap,
    );
  }
}

class _NotificationOption extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final Function(bool) onChanged;

  const _NotificationOption({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: Text(title),
      subtitle: Text(subtitle),
      value: value,
      onChanged: onChanged,
      activeColor: Colors.deepPurple,
    );
  }
}

class _HelpOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _HelpOption({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: Colors.deepPurple),
      title: Text(title),
      trailing: const Icon(Icons.arrow_forward_ios, size: 16),
      onTap: onTap,
    );
  }
}
