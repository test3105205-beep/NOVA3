import 'dart:convert';
import 'package:http/http.dart' as http;

Future<String> askNova({
  required String url,
  required String token,
  required List<Map<String, dynamic>> chat,
  required Map<String, dynamic> persona,
  required List<Map<String, dynamic>> memories,
  required String userName,
}) async {
  if (url.isEmpty || token.isEmpty) {
    return 'Bitte trag unter Einstellungen die Server-Adresse und das Passwort ein.';
  }
  try {
    final res = await http
        .post(
          Uri.parse(url),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'messages': chat
                .map((m) => {
                      'role': m['role'] == 'user' ? 'user' : 'nova',
                      'text': m['text'],
                    })
                .toList(),
            'persona': persona,
            'memories': memories.map((m) => m['text']).toList(),
            'userName': userName,
          }),
        )
        .timeout(const Duration(seconds: 60));
    if (res.statusCode == 200) {
      final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map;
      return data['reply'] as String;
    }
    if (res.statusCode == 401) {
      return 'Das Passwort stimmt nicht (Fehler 401).';
    }
    return 'Serverfehler ${res.statusCode}: ${utf8.decode(res.bodyBytes)}';
  } catch (e) {
    return 'Keine Verbindung: $e';
  }
}
