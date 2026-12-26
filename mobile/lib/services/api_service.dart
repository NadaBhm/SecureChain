import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  static const baseUrl =
      String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:8000');
  static String? token;
  static String role = 'consumer';

  static Future<dynamic> call(String path, {Object? body}) async {
    final headers = {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final uri = Uri.parse('$baseUrl$path');
    final r = await (body == null
            ? http.get(uri, headers: headers)
            : http.post(uri, headers: headers, body: jsonEncode(body)))
        .timeout(const Duration(seconds: 130));
    final data = jsonDecode(utf8.decode(r.bodyBytes));
    if (r.statusCode != 200) throw Exception(data['detail']);
    return data;
  }

  static Future<void> login(String email, String password) async {
    final r = await http.post(Uri.parse('$baseUrl/auth/login'),
        body: {'username': email, 'password': password});
    if (r.statusCode != 200) throw Exception('Incorrect email or password');
    token = jsonDecode(r.body)['access_token'];
    final payload = base64Url.normalize(token!.split('.')[1]);
    role = jsonDecode(utf8.decode(base64Url.decode(payload)))['role'];
  }
}
