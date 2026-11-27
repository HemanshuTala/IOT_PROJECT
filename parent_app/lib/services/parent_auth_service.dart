import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class LinkedUser {
  final String id;
  final String name;
  final String email;

  const LinkedUser({
    required this.id,
    required this.name,
    required this.email,
  });

  factory LinkedUser.fromJson(Map<String, dynamic> json) {
    return LinkedUser(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'email': email};
}

class ParentAccount {
  final String id;
  final String name;
  final String email;
  final String role;
  final String? linkedUserId;
  final LinkedUser? linkedUser;

  const ParentAccount({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.linkedUserId,
    this.linkedUser,
  });

  factory ParentAccount.fromJson(Map<String, dynamic> json) {
    return ParentAccount(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      role: json['role'] as String,
      linkedUserId: json['linkedUserId'] as String?,
      linkedUser: json['linkedUser'] != null
          ? LinkedUser.fromJson(json['linkedUser'] as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role,
        'linkedUserId': linkedUserId,
        'linkedUser': linkedUser?.toJson(),
      };
}

class ParentSession {
  final String token;
  final String backendUrl;
  final ParentAccount parent;

  const ParentSession({
    required this.token,
    required this.backendUrl,
    required this.parent,
  });

  ParentSession copyWith({ParentAccount? parent}) => ParentSession(
        token: token,
        backendUrl: backendUrl,
        parent: parent ?? this.parent,
      );
}

class ParentAuthService {
  static const _tokenKey = 'parent_auth_token_v1';
  static const _urlKey = 'parent_backend_url_v1';
  static const _userKey = 'parent_auth_profile_v1';

  Future<ParentSession?> loadSavedSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    final url = prefs.getString(_urlKey);
    final raw = prefs.getString(_userKey);
    if (token == null || url == null || raw == null) return null;
    try {
      return ParentSession(
        token: token,
        backendUrl: url,
        parent: ParentAccount.fromJson(jsonDecode(raw) as Map<String, dynamic>),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSession(ParentSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, session.token);
    await prefs.setString(_urlKey, session.backendUrl);
    await prefs.setString(_userKey, jsonEncode(session.parent.toJson()));
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
  }

  Future<ParentSession> login({
    required String backendUrl,
    required String email,
    required String password,
  }) async {
    final clean = _clean(backendUrl);
    final res = await http
        .post(
          Uri.parse('$clean/api/auth/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': email.trim(),
            'password': password,
            'role': 'parent',
          }),
        )
        .timeout(const Duration(seconds: 15));

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(body['error'] ?? 'Login failed');
    }

    final session = ParentSession(
      token: body['token'] as String,
      backendUrl: clean,
      parent: ParentAccount.fromJson(body['user'] as Map<String, dynamic>),
    );
    await saveSession(session);
    return session;
  }

  Future<ParentSession> register({
    required String backendUrl,
    required String name,
    required String email,
    required String password,
  }) async {
    final clean = _clean(backendUrl);
    final res = await http
        .post(
          Uri.parse('$clean/api/auth/register'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'name': name.trim(),
            'email': email.trim(),
            'password': password,
            'role': 'parent',
          }),
        )
        .timeout(const Duration(seconds: 15));

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(body['error'] ?? 'Registration failed');
    }

    final session = ParentSession(
      token: body['token'] as String,
      backendUrl: clean,
      parent: ParentAccount.fromJson(body['user'] as Map<String, dynamic>),
    );
    await saveSession(session);
    return session;
  }

  Future<ParentSession> linkUser({
    required ParentSession session,
    String? pairingCode,
    String? userEmail,
  }) async {
    final res = await http
        .post(
          Uri.parse('${session.backendUrl}/api/parent/link'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${session.token}',
          },
          body: jsonEncode({
            'pairingCode': pairingCode?.trim(),
            'userEmail': userEmail?.trim(),
          }),
        )
        .timeout(const Duration(seconds: 15));

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(body['error'] ?? 'Failed to link user');
    }

    final updated = session.copyWith(
      parent: ParentAccount.fromJson(body['user'] as Map<String, dynamic>),
    );
    await saveSession(updated);
    return updated;
  }

  String _clean(String url) {
    final t = url.trim();
    return t.endsWith('/') ? t.substring(0, t.length - 1) : t;
  }
}
