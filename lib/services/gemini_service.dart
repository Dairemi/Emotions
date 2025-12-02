import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';

class GeminiService {
  static const String _apiKey = 'AIzaSyAolPHWpfoK5Bn_gfWxUh_lr6m1M3ZFPUU';
  static const String _baseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent';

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
Eres un asistente especializado en salud mental y bienestar emocional. Tu propósito es ayudar a las personas a expresar sus emociones y reflexionar sobre su estado psicológico.

CONTEXTO DE LA CONVERSACIÓN:
$conversationContext

MENSAJE ACTUAL DEL USUARIO: "$userMessage"

INSTRUCCIONES ESTRICTAS:

1. RESPUESTAS BREVES: 
   - Máximo 80-100 palabras por respuesta
   - Sé conciso y directo
   - Solo extiende la respuesta si el usuario pide más detalles
   - Prioriza calidad sobre cantidad

2. ENFOQUE EMOCIONAL:
   - Solo temas de bienestar emocional
   - Ayuda a reflexionar, no a diagnosticar
   - Sé empático pero breve

3. SI EL USUARIO PIDE MÁS:
   - Puedes extenderte un poco más
   - Pero mantén el foco en lo esencial

4. EJEMPLOS DE RESPUESTAS BREVES:
   - "Entiendo cómo te sientes. ¿Quieres hablar más sobre eso?"
   - "Eso suena difícil. ¿Cómo te está afectando?"
   - "Me alegra que compartas eso. ¿En qué puedo ayudarte?"

Responde de manera breve, empática y enfocada en el bienestar emocional.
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
            'temperature': 0.7,
            'maxOutputTokens': 300,
            'topP': 0.8,
          }
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        String responseText =
            data['candidates'][0]['content']['parts'][0]['text'].trim();

        if (responseText.length > 500) {
          responseText = responseText.substring(0, 500) + '...';
        }

        return responseText;
      } else {
        return 'Entiendo. ¿Puedes contarme más sobre cómo te sientes?';
      }
    } catch (e) {
      return 'Estoy aquí para escucharte. ¿En qué puedo ayudarte?';
    }
  }

  Future<String> generateMotivationalQuote(
      Map<String, String?> userResponses, String detectedMood) async {
    try {
      final prompt = '''
Basándote en el estado emocional: $detectedMood

Genera UNA frase corta (máximo 15 palabras) en español que sea alentadora para el bienestar emocional.

La frase debe ser:
- Muy breve (máximo 15 palabras)
- Alentadora y positiva
- Relacionada con crecimiento personal

Ejemplos:
"Cada día es una nueva oportunidad para crecer"
"Tus emociones son válidas e importantes"
"Pequeños pasos llevan a grandes cambios"

Responde SOLO con la frase breve.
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
            'temperature': 0.7,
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
        return 'Tu bienestar es importante';
      }
    } catch (e) {
      return 'Hoy es un buen día';
    }
  }

  Future<List<Map<String, dynamic>>> generatePersonalizedRecommendations(
      String mood, int recommendationCount) async {
    try {
      final moodDescriptions = {
        'muy_bajo':
            'estado emocional muy bajo, con posible tristeza profunda o desánimo',
        'bajo':
            'estado emocional bajo, con sentimientos de desmotivación o melancolía',
        'moderado':
            'estado emocional equilibrado, con estabilidad pero espacio para mejora',
        'alto': 'estado emocional positivo, con buen ánimo y energía',
        'muy_alto':
            'estado emocional excelente, con mucha positividad y vitalidad'
      };

      final moodDescription =
          moodDescriptions[mood] ?? 'estado emocional actual';

      final prompt = '''
Eres un especialista en bienestar emocional. Genera $recommendationCount recomendaciones breves y prácticas para una persona con $moodDescription.

REGLAS ESTRICTAS:
- Genera EXACTAMENTE $recommendationCount recomendaciones
- Cada recomendación debe tener:
  * Título: máximo 3 palabras
  * Descripción: máximo 8 palabras
  * Categoría: una de estas: [meditación, ejercicio, social, creatividad, autocuidado, reflexión, naturaleza, música]

- Las recomendaciones deben ser VARIADAS en categorías
- Deben ser acciones concretas y realizables
- Adaptadas al estado emocional: $mood

FORMATO DE RESPUESTA (JSON):
{
  "recommendations": [
    {
      "title": "Título breve",
      "description": "Descripción corta",
      "category": "categoría",
      "icon": "icon_name",
      "color": "color_name"
    }
  ]
}

ICONOS DISPONIBLES: self_improvement, nature, music_note, directions_walk, people, book, favorite, lightbulb, spa, water_drop, local_cafe, fitness_center

COLORES DISPONIBLES: blue, green, purple, orange, pink, teal, amber, indigo

Ejemplo para estado bajo:
{
  "recommendations": [
    {
      "title": "Respira consciente",
      "description": "5 minutos de respiración profunda",
      "category": "meditación",
      "icon": "self_improvement",
      "color": "blue"
    }
  ]
}

Responde SOLO con el JSON, sin texto adicional.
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
            'maxOutputTokens': 800,
            'topP': 0.9,
          }
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final responseText =
            data['candidates'][0]['content']['parts'][0]['text'];

        // Extraer JSON de la respuesta
        final jsonMatch = RegExp(r'\{.*\}').firstMatch(responseText);
        if (jsonMatch != null) {
          final jsonString = jsonMatch.group(0);
          if (jsonString != null) {
            final jsonData = jsonDecode(jsonString);
            final recommendations =
                List<Map<String, dynamic>>.from(jsonData['recommendations']);

            // Mapear iconos y colores a valores de Flutter
            return recommendations.map((rec) {
              return {
                'title': rec['title'] ?? 'Recomendación',
                'description': rec['description'] ?? 'Acción beneficiosa',
                'category': rec['category'] ?? 'bienestar',
                'icon':
                    _mapIconName(rec['icon']?.toString() ?? 'self_improvement'),
                'color': _mapColorName(rec['color']?.toString() ?? 'blue'),
              };
            }).toList();
          }
        }
      }

      // Fallback si hay error
      return _getFallbackRecommendations(mood, recommendationCount);
    } catch (e) {
      print('❌ Error generando recomendaciones: $e');
      return _getFallbackRecommendations(mood, recommendationCount);
    }
  }

  // Mapear nombres de iconos a IconData
  IconData _mapIconName(String iconName) {
    final iconMap = {
      'self_improvement': Icons.self_improvement,
      'nature': Icons.nature,
      'music_note': Icons.music_note,
      'directions_walk': Icons.directions_walk,
      'people': Icons.people,
      'book': Icons.book,
      'favorite': Icons.favorite,
      'lightbulb': Icons.lightbulb,
      'spa': Icons.spa,
      'water_drop': Icons.water_drop,
      'local_cafe': Icons.local_cafe,
      'fitness_center': Icons.fitness_center,
    };
    return iconMap[iconName] ?? Icons.self_improvement;
  }

  // Mapear nombres de colores a Color
  Color _mapColorName(String colorName) {
    final colorMap = {
      'blue': Colors.blue,
      'green': Colors.green,
      'purple': Colors.purple,
      'orange': Colors.orange,
      'pink': Colors.pink,
      'teal': Colors.teal,
      'amber': Colors.amber,
      'indigo': Colors.indigo,
    };
    return colorMap[colorName] ?? Colors.blue;
  }

  // Recomendaciones de respaldo
  List<Map<String, dynamic>> _getFallbackRecommendations(
      String mood, int count) {
    final allRecommendations = {
      'muy_bajo': [
        {
          'icon': Icons.self_improvement,
          'title': 'Respira profundamente',
          'description': 'Toma 5 respiraciones conscientes',
          'color': Colors.blue,
          'category': 'meditación'
        },
        {
          'icon': Icons.nature,
          'title': 'Sal a caminar',
          'description': '15 minutos al aire libre',
          'color': Colors.green,
          'category': 'naturaleza'
        },
        {
          'icon': Icons.music_note,
          'title': 'Escucha música',
          'description': 'Tu canción favorita',
          'color': Colors.purple,
          'category': 'música'
        },
      ],
      'bajo': [
        {
          'icon': Icons.directions_walk,
          'title': 'Camina un poco',
          'description': '20 minutos de paseo',
          'color': Colors.green,
          'category': 'ejercicio'
        },
        {
          'icon': Icons.people,
          'title': 'Habla con alguien',
          'description': 'Comparte tus sentimientos',
          'color': Colors.blue,
          'category': 'social'
        },
        {
          'icon': Icons.book,
          'title': 'Lee algo',
          'description': '10 minutos de lectura',
          'color': Colors.orange,
          'category': 'reflexión'
        },
      ],
      'moderado': [
        {
          'icon': Icons.self_improvement,
          'title': 'Medita',
          'description': '10 minutos de mindfulness',
          'color': Colors.blue,
          'category': 'meditación'
        },
        {
          'icon': Icons.fitness_center,
          'title': 'Ejercicio suave',
          'description': 'Estiramientos básicos',
          'color': Colors.green,
          'category': 'ejercicio'
        },
        {
          'icon': Icons.lightbulb,
          'title': 'Aprende algo',
          'description': 'Nuevo conocimiento',
          'color': Colors.orange,
          'category': 'creatividad'
        },
      ],
      'alto': [
        {
          'icon': Icons.celebration,
          'title': 'Celebra',
          'description': 'Reconoce tus logros',
          'color': Colors.orange,
          'category': 'reflexión'
        },
        {
          'icon': Icons.share,
          'title': 'Comparte',
          'description': 'Tu energía positiva',
          'color': Colors.pink,
          'category': 'social'
        },
        {
          'icon': Icons.self_improvement,
          'title': 'Medita en gratitud',
          'description': 'Agradece lo bueno',
          'color': Colors.blue,
          'category': 'meditación'
        },
      ],
      'muy_alto': [
        {
          'icon': Icons.celebration,
          'title': 'Disfruta el momento',
          'description': 'Presencia plena',
          'color': Colors.orange,
          'category': 'reflexión'
        },
        {
          'icon': Icons.people,
          'title': 'Inspira a otros',
          'description': 'Comparte tu bienestar',
          'color': Colors.pink,
          'category': 'social'
        },
        {
          'icon': Icons.fitness_center,
          'title': 'Ejercicio energético',
          'description': 'Libera energía positiva',
          'color': Colors.green,
          'category': 'ejercicio'
        },
      ],
    };

    final recommendations =
        allRecommendations[mood] ?? allRecommendations['moderado']!;
    return (recommendations.toList()..shuffle()).take(count).toList();
  }
}
