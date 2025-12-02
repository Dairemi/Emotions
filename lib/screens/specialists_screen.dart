import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class SpecialistsScreen extends StatelessWidget {
  const SpecialistsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Especialistas',
          style: TextStyle(
            color: Colors.deepPurple,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Colors.deepPurple),
      ),
      body: const Padding(
        padding: EdgeInsets.all(16.0),
        child: SpecialistsList(),
      ),
    );
  }
}

class SpecialistsList extends StatelessWidget {
  const SpecialistsList({super.key});

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> specialists = [
      {
        'name': 'Dra. María González',
        'specialty': 'Psicóloga Clínica',
        'cedula': 'PSI-123456',
        'email': 'dra.maria.gonzalez@mindful.com',
        'phone': '522481296129',
        'avatar': '👩‍⚕️',
        'color': Colors.purple,
      },
      {
        'name': 'Dr. Carlos Rodríguez',
        'specialty': 'Psiquiatra',
        'cedula': 'PSQ-789012',
        'email': 'dr.carlos.rodriguez@mindful.com',
        'phone': '522481296130',
        'avatar': '👨‍⚕️',
        'color': Colors.blue,
      },
      {
        'name': 'Lic. Ana Martínez',
        'specialty': 'Terapeuta Familiar',
        'cedula': 'TER-345678',
        'email': 'lic.ana.martinez@mindful.com',
        'phone': '522481296131',
        'avatar': '💁‍♀️',
        'color': Colors.green,
      },
      {
        'name': 'Dr. Roberto Sánchez',
        'specialty': 'Psicólogo Educativo',
        'cedula': 'PSI-901234',
        'email': 'dr.roberto.sanchez@mindful.com',
        'phone': '522481296132',
        'avatar': '👨‍🎓',
        'color': Colors.orange,
      },
    ];

    return ListView.builder(
      itemCount: specialists.length,
      itemBuilder: (context, index) {
        final specialist = specialists[index];
        return SpecialistCard(
          name: specialist['name'] as String,
          specialty: specialist['specialty'] as String,
          cedula: specialist['cedula'] as String,
          email: specialist['email'] as String,
          phone: specialist['phone'] as String,
          avatar: specialist['avatar'] as String,
          color: specialist['color'] as Color,
        );
      },
    );
  }
}

class SpecialistCard extends StatelessWidget {
  final String name;
  final String specialty;
  final String cedula;
  final String email;
  final String phone;
  final String avatar;
  final Color color;

  const SpecialistCard({
    super.key,
    required this.name,
    required this.specialty,
    required this.cedula,
    required this.email,
    required this.phone,
    required this.avatar,
    required this.color,
  });

  Future<void> _launchWhatsApp(BuildContext context, String phone) async {
    try {
      final cleanPhone = phone.replaceAll(RegExp(r'[+\s]'), '');

      // ⭐ Mensaje opcional prellenado (cámbialo si quieres)
      final message = Uri.encodeComponent(
          "Hola, me gustaria pedir informacion sobre consultas.");

      final url = "https://wa.me/$cleanPhone?text=$message";

      print("🔗 URL WhatsApp: $url");

      final uri = Uri.parse(url);

      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        _showErrorSnackbar(
            context, "No se pudo abrir WhatsApp. ¿Está instalada la app?");
      }
    } catch (e) {
      _showErrorSnackbar(context, "Error: $e");
    }
  }

  void _showErrorSnackbar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: Center(
                    child: Text(
                      avatar,
                      style: const TextStyle(fontSize: 24),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.deepPurple,
                        ),
                      ),
                      Text(
                        specialty,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildInfoRow('📋', 'Cédula Profesional:', cedula),
            _buildInfoRow('📧', 'Correo:', email),
            _buildInfoRow('📱', 'Teléfono:', _formatPhoneForDisplay(phone)),
            const SizedBox(height: 16),

            // Botón de WhatsApp
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _launchWhatsApp(context, phone),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.chat, size: 20),
                label: const Text(
                  'Contactar por WhatsApp',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatPhoneForDisplay(String phone) {
    if (phone.length == 12 || phone.length == 11) {
      return '+${phone.substring(0, 2)} '
          '${phone.substring(2, 5)} '
          '${phone.substring(5, 8)} '
          '${phone.substring(8)}';
    }
    return '+$phone';
  }

  Widget _buildInfoRow(String icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(icon, style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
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
