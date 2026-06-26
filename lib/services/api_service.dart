import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  // For local testing on a real phone, use your laptop local IP.
  // For production, replace with your Render backend URL.
  //static const String baseUrl = "http://192.168.100.5:8000/api";
  // Example production:
   static const String baseUrl = "https://voice-pay-backend.onrender.com/api";

  static const Duration requestTimeout = Duration(seconds: 30);

  static Map<String, String> get _headers => {
        "Content-Type": "application/json",
        "Accept": "application/json",
      };

  static Map<String, dynamic> _safeDecode(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);

      if (decoded is Map<String, dynamic>) {
        return decoded;
      }

      return {
        "success": false,
        "message": "Unexpected server response format",
        "status_code": response.statusCode,
        "raw_body": response.body,
      };
    } catch (_) {
      return {
        "success": false,
        "message": "Invalid server response",
        "status_code": response.statusCode,
        "raw_body": response.body,
      };
    }
  }

  static Future<Map<String, dynamic>> _post(
    String endpoint,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse("$baseUrl/$endpoint"),
            headers: _headers,
            body: jsonEncode(body),
          )
          .timeout(requestTimeout);

      return _safeDecode(response);
    } on TimeoutException {
      return {
        "success": false,
        "message": "Request timed out. Please check your connection and try again.",
      };
    } catch (e) {
      return {
        "success": false,
        "message": "Request failed: $e",
      };
    }
  }

  static Future<Map<String, dynamic>> _get(String endpoint) async {
    try {
      final response = await http
          .get(
            Uri.parse("$baseUrl/$endpoint"),
            headers: _headers,
          )
          .timeout(requestTimeout);

      return _safeDecode(response);
    } on TimeoutException {
      return {
        "success": false,
        "message": "Request timed out. Please check your connection and try again.",
      };
    } catch (e) {
      return {
        "success": false,
        "message": "Request failed: $e",
      };
    }
  }

  static Future<Map<String, dynamic>> registerUser({
    required String name,
    required String phone,
    required String passphrase,
  }) async {
    return _post(
      "register/",
      {
        "name": name,
        "phone": phone,
        "passphrase": passphrase,
      },
    );
  }

  static Future<Map<String, dynamic>> loginUser({
    required String phone,
    required String passphrase,
  }) async {
    return _post(
      "login/",
      {
        "phone": phone,
        "passphrase": passphrase,
      },
    );
  }

  static Future<Map<String, dynamic>> checkBalance({
    required String phone,
  }) async {
    return _post(
      "check-balance/",
      {
        "phone": phone,
      },
    );
  }

  static Future<Map<String, dynamic>> processVoice({
    required String userPhone,
    required String text,
  }) async {
    return _post(
      "process-voice/",
      {
        "user_phone": userPhone,
        "text": text,
      },
    );
  }

  static Future<Map<String, dynamic>> getTransactionStatus({
    required int transactionId,
  }) async {
    return _get("transactions/$transactionId/");
  }
}