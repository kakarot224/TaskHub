import 'dart:convert';
import 'package:http/http.dart' as http;

class EmailService {
  final String serviceId = 'taskhub_service224';   // ton Service ID
  final String templateId = 'template_uwcd4xx'; // ton Template ID
  final String userId = 'user_qR6FeqggqQ_RVvOpISqXr';         // ta Public Key

  Future<void> sendWelcomeEmail(String email, String name, String uid) async {
    final url = Uri.parse('https://api.emailjs.com/api/v1.0/email/send');
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'service_id': serviceId,
        'template_id': templateId,
        'user_id': userId,
        'template_params': {
          'to_email': email,
          'user_name': name,
          'user_uid': uid,
        },
      }),
    );

    if (response.statusCode == 200) {
      print('✅ Email envoyé à $email');
    } else {
      print('❌ Erreur EmailJS: ${response.body}');
    }
  }
}
