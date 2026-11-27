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

class AppAccount {
  final String id;
  final String name;
  final String email;
  final String role; // 'user' or 'parent'
  final String phone;
  final String? pairingCode;
  final String? linkedUserId;
  final LinkedUser? linkedUser;

  const AppAccount({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone = '',
    this.pairingCode,
    this.linkedUserId,
    this.linkedUser,
  });

  bool get isParent => role == 'parent';

  factory AppAccount.fromJson(Map<String, dynamic> json) {
    return AppAccount(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      role: json['role'] as String,
      phone: (json['phone'] as String?) ?? '',
      pairingCode: json['pairingCode'] as String?,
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
        'phone': phone,
        'pairingCode': pairingCode,
        'linkedUserId': linkedUserId,
        'linkedUser': linkedUser?.toJson(),
      };
}

class AuthSession {
  final String token;
  final String backendUrl;
  final AppAccount account;

  const AuthSession({
    required this.token,
    required this.backendUrl,
    required this.account,
  });

  AuthSession copyWith({AppAccount? account}) => AuthSession(
        token: token,
        backendUrl: backendUrl,
        account: account ?? this.account,
      );
}

class AuthService {
  static const _tokenKey = 'unified_auth_token_v1';
  static const _urlKey = 'unified_auth_url_v1';
  static const _profileKey = 'unified_auth_profile_v1';

  Future<AuthSession?> loadSavedSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    final url = prefs.getString(_urlKey);
    final raw = prefs.getString(_profileKey);
    if (token == null || url == null || raw == null) return null;
    try {
      return AuthSession(
        token: token,
        backendUrl: url,
        account: AppAccount.fromJson(jsonDecode(raw) as Map<String, dynamic>),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSession(AuthSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, session.token);
    await prefs.setString(_urlKey, session.backendUrl);
    await prefs.setString(_profileKey, jsonEncode(session.account.toJson()));
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_profileKey);
  }

  Future<AuthSession> login({
    required String backendUrl,
    required String email,
    required String password,
    String? role,
    String? phone,
  }) async {
    final clean = _clean(backendUrl);
    final res = await http
        .post(
          Uri.parse('$clean/api/auth/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': email.trim(),
            'password': password,
            'role': ?role,
            if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
          }),
        )
        .timeout(const Duration(seconds: 15));

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(body['error'] ?? 'Login failed');
    }

    final session = AuthSession(
      token: body['token'] as String,
      backendUrl: clean,
      account: AppAccount.fromJson(body['user'] as Map<String, dynamic>),
    );
    await saveSession(session);
    return session;
  }

  Future<AuthSession> register({
    required String backendUrl,
    required String name,
    required String email,
    required String password,
    required String role,
    String? phone,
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
            'role': role,
            if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
          }),
        )
        .timeout(const Duration(seconds: 15));

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(body['error'] ?? 'Registration failed');
    }

    final session = AuthSession(
      token: body['token'] as String,
      backendUrl: clean,
      account: AppAccount.fromJson(body['user'] as Map<String, dynamic>),
    );
    await saveSession(session);
    return session;
  }

  Future<AuthSession> linkUser({
    required AuthSession session,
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
      account: AppAccount.fromJson(body['user'] as Map<String, dynamic>),
    );
    await saveSession(updated);
    return updated;
  }

  String _clean(String url) {
    final t = url.trim();
    return t.endsWith('/') ? t.substring(0, t.length - 1) : t;
  }
}
