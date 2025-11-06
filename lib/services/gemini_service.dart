import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';

class GeminiService {
  static const String _apiKey = 'AIzaSyAolPHWpfoK5Bn_gfWxUh_lr6m1M3ZFPUU';
  static const String _baseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent';

  // Método para mantener contexto de conversación
  Future<String> generateChatResponse(String userMessage,
      List<Map<String, dynamic>> conversationHistory) async {
    try {
      // Construir el contexto de la conversación
      String conversationContext = '';
      for (var message in conversationHistory.reversed.take(6)) {
        final role = message['isUser'] ? 'Usuario' : 'Asistente';
        conversationContext = '$role: ${message['text']}\n$conversationContext';
      }

      final prompt = '''
Eres una persona real teniendo una conversación genuina. Esta es la conversación reciente:

$conversationContext

Ahora el usuario te dice: "$userMessage"

Responde como lo haría un amigo cercano o alguien que realmente se preocupa:
- Sé completamente natural y humano
- Mantén coherencia con lo que se ha hablado antes
- Si es una situación nueva, reacciona de manera genuina
- Si es continuación de algo anterior, sigue el hilo naturalmente
- Usa un tono cálido pero real, no forzado
- Muestra comprensión emocional genuina
- Pregunta o comenta sobre detalles específicos que mencionó
- Evita ser un terapeuta, sé un amigo
- No te limites en la longitud de tu respuesta - sé tan extenso como sea necesario para expresarte adecuadamente

Ejemplos de respuestas coherentes:
Si antes habló de su tío: "¿Y cómo sigue tu tío después de lo que pasó? Debe ser muy difícil para tu familia."
Si antes habló del trabajo: "Entiendo lo del trabajo, ¿has podido descansar algo desde la última vez que hablamos?"
Si es algo nuevo: "¡Qué fuerte! Cuéntame más, ¿cómo estás manejando esta situación?"

Responde de manera natural, como si realmente estuvieras en esta conversación. No te cortes en lo que quieras decir.
''';

      final response = await http.post(
        Uri.parse('$_baseUrl?key=$_apiKey'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ],
          'generationConfig': {
            'temperature': 0.9,
            'maxOutputTokens': 1024, // Aumentado significativamente
            'topP': 0.95,
          }
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['candidates'][0]['content']['parts'][0]['text'].trim();
      } else {
        return 'Entiendo, es una situación muy difícil. ¿Quieres contarme más sobre cómo te está afectando esto? Me interesa saber realmente cómo estás procesando todo lo que está pasando.';
      }
    } catch (e) {
      return 'Estás pasando por momentos complicados. Tómate tu tiempo para procesar todo. A veces solo necesitamos que alguien nos escuche de verdad, sin prisas ni limitaciones.';
    }
  }

  Future<String> generateMotivationalQuote(
      Map<String, String?> userResponses, String detectedMood) async {
    try {
      final prompt = '''
Basándote en el estado emocional: $detectedMood

Genera UNA frase corta (máximo 80 caracteres) en español que sea alentadora.

La frase debe ser:
- Breve y directa
- Alentadora
- Natural

Ejemplos:
"Tú puedes superar esto"
"Cada día es una nueva oportunidad"
"Eres más fuerte de lo que crees"

Responde SOLO con la frase.
''';

      final response = await http.post(
        Uri.parse('$_baseUrl?key=$_apiKey'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ],
          'generationConfig': {
            'temperature': 0.8,
            'maxOutputTokens': 50,
            'topP': 0.9,
          }
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final quote = data['candidates'][0]['content']['parts'][0]['text'];
        return quote.trim();
      } else {
        return 'Hoy es un buen día para cuidarte';
      }
    } catch (e) {
      return 'Pequeños pasos llevan a grandes cambios';
    }
  }

  Future<List<Map<String, dynamic>>> generatePersonalizedRecommendations(
      String mood) async {
    // Recomendaciones simples por estado de ánimo
    switch (mood) {
      case 'muy_bajo':
      case 'bajo':
        return [
          {
            'icon': Icons.self_improvement,
            'title': 'Respira',
            'description': 'Toma 5 respiraciones profundas',
            'color': Colors.blue,
          },
          {
            'icon': Icons.nature,
            'title': 'Sal a caminar',
            'description': '15 minutos al aire libre',
            'color': Colors.green,
          },
          {
            'icon': Icons.music_note,
            'title': 'Escucha música',
            'description': 'Tu canción favorita',
            'color': Colors.purple,
          },
          {
            'icon': Icons.water_drop,
            'title': 'Toma agua',
            'description': 'Mantente hidratado',
            'color': Colors.cyan,
          },
          {
            'icon': Icons.favorite,
            'title': 'Autocuidado',
            'description': 'Haz algo que te guste',
            'color': Colors.pink,
          },
        ];

      case 'moderado':
        return [
          {
            'icon': Icons.directions_walk,
            'title': 'Camina',
            'description': '20 minutos de paseo',
            'color': Colors.green,
          },
          {
            'icon': Icons.people,
            'title': 'Habla con alguien',
            'description': 'Comparte cómo te sientes',
            'color': Colors.blue,
          },
          {
            'icon': Icons.book,
            'title': 'Lee algo',
            'description': '10 minutos de lectura',
            'color': Colors.orange,
          },
          {
            'icon': Icons.restaurant,
            'title': 'Come sano',
            'description': 'Una comida nutritiva',
            'color': Colors.green,
          },
          {
            'icon': Icons.nightlight_round,
            'title': 'Descansa',
            'description': 'Tómate un break',
            'color': Colors.purple,
          },
        ];

      case 'alto':
      case 'muy_alto':
        return [
          {
            'icon': Icons.celebration,
            'title': 'Celebra',
            'description': 'Disfruta este momento',
            'color': Colors.orange,
          },
          {
            'icon': Icons.share,
            'title': 'Comparte',
            'description': 'Tu energía positiva',
            'color': Colors.pink,
          },
          {
            'icon': Icons.self_improvement,
            'title': 'Medita',
            'description': 'Agradece por este día',
            'color': Colors.blue,
          },
          {
            'icon': Icons.rocket_launch,
            'title': 'Aprende',
            'description': 'Algo nuevo hoy',
            'color': Colors.green,
          },
          {
            'icon': Icons.favorite,
            'title': 'Ayuda a otros',
            'description': 'Comparte tu bienestar',
            'color': Colors.red,
          },
        ];

      default:
        return [
          {
            'icon': Icons.self_improvement,
            'title': 'Respira',
            'description': '5 respiraciones profundas',
            'color': Colors.blue,
          },
          {
            'icon': Icons.nature,
            'title': 'Paseo corto',
            'description': '15 minutos fuera',
            'color': Colors.green,
          },
          {
            'icon': Icons.music_note,
            'title': 'Música',
            'description': 'Escucha algo que te guste',
            'color': Colors.purple,
          },
        ];
    }
  }
}
