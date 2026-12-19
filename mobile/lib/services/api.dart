import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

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

  /// Adresse par défaut : l'émulateur Android voit le Mac en 10.0.2.2,
  /// le simulateur iOS en localhost. Sur un vrai iPhone, mettre l'IP du Mac (ex. http://192.168.1.20:8000).
  static String get defaultBaseUrl =>
      Platform.isAndroid ? 'http://10.0.2.2:8000' : 'http://localhost:8000';

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    baseUrl = prefs.getString('baseUrl') ?? defaultBaseUrl;
    _token = await _secure.read(key: 'token');
    if (_token != null) {
      try {
        user = await get('/me');
      } catch (_) {
        await logout();
      }
    }
  }

  Future<void> setBaseUrl(String url) async {
    baseUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('baseUrl', baseUrl);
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

  /// Le serveur répond-il ? (indicateur sur l'écran de connexion)
  Future<bool> ping() async {
    try {
      final r = await http.get(Uri.parse('$baseUrl/health')).timeout(const Duration(seconds: 4));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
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

  Future<void> login(String email, String password) async {
    final data = await post('/auth/login', {'email': email, 'password': password});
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
