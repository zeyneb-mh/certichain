import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Client unique pour parler au backend FastAPI.
class Api {
  Api._();
  static final Api instance = Api._();

  final _secure = const FlutterSecureStorage();
  String? _token;
  Map<String, dynamic>? user;
  late String baseUrl;

  /// Serveur en ligne (Render). Pour tester avec le serveur du Mac, lancer l'app avec
  /// --dart-define=API_URL=http://<IP-du-Mac>:8000
  static const String defaultBaseUrl =
      String.fromEnvironment('API_URL', defaultValue: 'https://certichain-api-m8zu.onrender.com');

  Future<void> init() async {
    baseUrl = defaultBaseUrl;
    _token = await _secure.read(key: 'token');
    if (_token != null) {
      try {
        user = await get('/me');
      } catch (_) {
        await logout();
      }
    }
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  dynamic _decode(http.Response r) {
    final body = r.body.isEmpty ? null : jsonDecode(utf8.decode(r.bodyBytes));
    if (r.statusCode >= 400) {
      final detail = body is Map ? body['detail'] : null;
      throw ApiException(detail is String ? detail : 'Erreur ${r.statusCode}');
    }
    return body;
  }

  Future<dynamic> get(String path) async {
    try {
      final r = await http
          .get(Uri.parse('$baseUrl$path'), headers: _headers)
          .timeout(const Duration(seconds: 30));
      return _decode(r);
    } on SocketException {
      throw ApiException('Serveur injoignable ($baseUrl)');
    }
  }

  Future<dynamic> post(String path, [Map<String, dynamic>? body]) async {
    try {
      final r = await http
          .post(Uri.parse('$baseUrl$path'), headers: _headers, body: jsonEncode(body ?? {}))
          .timeout(const Duration(seconds: 90));
      return _decode(r);
    } on SocketException {
      throw ApiException('Serveur injoignable ($baseUrl)');
    }
  }

  Future<dynamic> patch(String path, Map<String, dynamic> body) async {
    final r = await http.patch(Uri.parse('$baseUrl$path'), headers: _headers, body: jsonEncode(body));
    return _decode(r);
  }

  Future<dynamic> delete(String path) async {
    final r = await http.delete(Uri.parse('$baseUrl$path'), headers: _headers);
    return _decode(r);
  }

  /// Télécharge un fichier binaire (ex. le PDF d'un diplôme).
  Future<List<int>> getBytes(String path) async {
    try {
      final r = await http
          .get(Uri.parse('$baseUrl$path'), headers: _headers)
          .timeout(const Duration(seconds: 60));
      if (r.statusCode >= 400) _decode(r);
      return r.bodyBytes;
    } on SocketException {
      throw ApiException('Serveur injoignable ($baseUrl)');
    }
  }

  Future<dynamic> uploadPdf(String path, String filePath) async {
    final req = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'));
    if (_token != null) req.headers['Authorization'] = 'Bearer $_token';
    req.files.add(await http.MultipartFile.fromPath('file', filePath));
    final streamed = await req.send().timeout(const Duration(seconds: 60));
    return _decode(await http.Response.fromStream(streamed));
  }

  /// Connexion. Retourne null si la session est ouverte, ou la demande de code
  /// (`challenge`, `sent_to`, `reason`) quand un code envoyé par e-mail est nécessaire.
  Future<Map<String, dynamic>?> login(String email, String password, {String? role}) async {
    final data = Map<String, dynamic>.from(
        await post('/auth/login', {'email': email, 'password': password, if (role != null) 'role': role}));
    if (data['otp_required'] == true) return data;
    await _open(data);
    return null;
  }

  Future<void> verifyOtp(String challenge, String code) async {
    await _open(Map<String, dynamic>.from(await post('/auth/verify-otp', {'challenge': challenge, 'code': code})));
  }

  Future<Map<String, dynamic>> resendOtp(String challenge) async =>
      Map<String, dynamic>.from(await post('/auth/resend-otp', {'challenge': challenge}));

  Future<void> _open(Map<String, dynamic> data) async {
    _token = data['token'];
    user = Map<String, dynamic>.from(data['user']);
    await _secure.write(key: 'token', value: _token);
  }

  Future<void> logout() async {
    _token = null;
    user = null;
    await _secure.delete(key: 'token');
  }

  String get role => user?['role'] ?? '';
}
