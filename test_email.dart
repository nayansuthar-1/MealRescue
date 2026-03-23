import 'dart:convert';
import 'package:http/http.dart' as http;

Future<void> main() async {
  print('Testing EmailJS connection...');
  try {
    final response = await http.post(
      Uri.parse('https://api.emailjs.com/api/v1.0/email/send'),
      headers: {
        'origin': 'http://localhost',
        'Content-Type': 'application/json',
      },
      body: json.encode({
        'service_id': 'service_o38edns',
        'template_id': 'template_hndobia',
        'user_id': '6b3Ghbii-1jXhJjQs',
        'template_params': {
          'message': 'This is a test message to verify EmailJS configuration.',
        }
      }),
    );
    print('Status Code: ${response.statusCode}');
    print('Response Body: ${response.body}');
  } catch (e) {
    print('Error: $e');
  }
}
