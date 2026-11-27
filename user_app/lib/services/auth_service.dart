import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AuthUser {
  final String id;
  final String name;
  final String email;
  final String role;
  final String? pairingCode;

  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.pairingCode,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      role: json['role'] as String,
      pairingCode: json['pairingCode'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role,
        'pairingCode': pairingCode,
      };
}

class AuthSession {
  final String token;
  final AuthUser user;

  const AuthSession({required this.token, required this.user});
}

class AuthService {
  static const _tokenKey = 'user_auth_token_v1';
  static const _userKey = 'user_auth_profile_v1';

  Future<AuthSession?> loadSavedSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    final rawUser = prefs.getString(_userKey);
    if (token == null || rawUser == null) return null;
    try {
      return AuthSession(
        token: token,
        user: AuthUser.fromJson(jsonDecode(rawUser) as Map<String, dynamic>),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveSession(AuthSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, session.token);
    await prefs.setString(_userKey, jsonEncode(session.user.toJson()));
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
  }

  Future<AuthSession> login({
    required String backendUrl,
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('${_cleanUrl(backendUrl)}/api/auth/login');
    final res = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': email.trim(),
            'password': password,
            'role': 'user',
          }),
        )
        .timeout(const Duration(seconds: 15));

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(body['error'] ?? 'Login failed');
    }

    final session = AuthSession(
      token: body['token'] as String,
      user: AuthUser.fromJson(body['user'] as Map<String, dynamic>),
    );
    await _saveSession(session);
    return session;
  }

  Future<AuthSession> register({
    required String backendUrl,
    required String name,
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('${_cleanUrl(backendUrl)}/api/auth/register');
    final res = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'name': name.trim(),
            'email': email.trim(),
            'password': password,
            'role': 'user',
          }),
        )
        .timeout(const Duration(seconds: 15));

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(body['error'] ?? 'Registration failed');
    }

    final session = AuthSession(
      token: body['token'] as String,
      user: AuthUser.fromJson(body['user'] as Map<String, dynamic>),
    );
    await _saveSession(session);
    return session;
  }

  String _cleanUrl(String url) {
    final t = url.trim();
    return t.endsWith('/') ? t.substring(0, t.length - 1) : t;
  }
}
