import 'dart:convert';
import 'package:http/http.dart' as http;
import 'app_config.dart';

class LoyaltyApiService {
  static Uri get _endpoint => Uri.parse('${AppConfig.backendBaseUrl}/api/loyalty');

  static Future<Map<String, dynamic>> fetchServerTimeAndConfig() async {
    try {
      final resp = await http.get(_endpoint).timeout(const Duration(seconds: 10));
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      return data;
    } catch (e) {
      return {'ok': false, 'error': 'Gagal cek waktu server: $e'};
    }
  }

  static Future<Map<String, dynamic>> postAction(
    String action, {
    String? sessionToken,
    Map<String, dynamic> body = const {},
  }) async {
    try {
      final headers = <String, String>{
        'Content-Type': 'application/json',
        if (sessionToken != null && sessionToken.isNotEmpty) 'Authorization': 'Bearer $sessionToken',
      };
      final payload = {'action': action, ...body};
      final resp = await http
          .post(_endpoint, headers: headers, body: jsonEncode(payload))
          .timeout(const Duration(seconds: 15));
      final decoded = jsonDecode(resp.body);
      if (decoded is Map<String, dynamic>) return decoded;
      return {'ok': false, 'error': 'Respons server tidak valid (${resp.statusCode})'};
    } catch (e) {
      return {'ok': false, 'error': 'Koneksi server gagal: $e'};
    }
  }
}
