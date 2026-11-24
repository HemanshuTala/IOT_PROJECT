import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_profile.dart';

class AuthService {
  static const String _keyToken = 'auth_token';
  static const String _keyUserData = 'user_profile_data';

  String? _token;
  UserProfile? _currentUser;

  String? get token => _token;
  UserProfile? get currentUser => _currentUser;
  bool get isAuthenticated => _token != null && _token!.isNotEmpty;

  // Initialize and load saved session
  Future<UserProfile?> init(String backendUrl) async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_keyToken);
    final rawUser = prefs.getString(_keyUserData);

    if (_token != null && rawUser != null) {
      try {
        _currentUser = UserProfile.fromJson(jsonDecode(rawUser));
        // Verify with backend silently
        getMe(backendUrl).catchError((_) => null);
      } catch (_) {}
    }
    return _currentUser;
  }

  // Register
  Future<UserProfile> register({
    required String backendUrl,
    required String name,
    required String phoneNumber,
    String? email,
    required String password,
    required String role,
  }) async {
    final uri = Uri.parse('$backendUrl/api/auth/register');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'name': name,
        'phoneNumber': phoneNumber,
        'email': email,
        'password': password,
        'role': role,
      }),
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 201 && data['success'] == true) {
      _token = data['token'];
      _currentUser = UserProfile.fromJson(data['user']);
      await _persistSession();
      return _currentUser!;
    } else {
      throw Exception(data['error'] ?? 'Registration failed');
    }
  }

  // Login
  Future<UserProfile> login({
    required String backendUrl,
    required String identifier,
    required String password,
  }) async {
    final uri = Uri.parse('$backendUrl/api/auth/login');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'identifier': identifier,
        'password': password,
      }),
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data['success'] == true) {
      _token = data['token'];
      _currentUser = UserProfile.fromJson(data['user']);
      await _persistSession();
      return _currentUser!;
    } else {
      throw Exception(data['error'] ?? 'Login failed. Please check credentials.');
    }
  }

  // Quick accessible login for blind user / child
  Future<UserProfile> quickChildLogin({
    required String backendUrl,
    required String phoneNumber,
    String name = 'Alex (Child)',
    String pin = '123456',
  }) async {
    final uri = Uri.parse('$backendUrl/api/auth/quick-child-login');
    final response = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'phoneNumber': phoneNumber,
        'name': name,
        'pin': pin,
      }),
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data['success'] == true) {
      _token = data['token'];
      _currentUser = UserProfile.fromJson(data['user']);
      await _persistSession();
      return _currentUser!;
    } else {
      throw Exception(data['error'] ?? 'Quick login failed');
    }
  }

  // Fetch current user from backend
  Future<UserProfile?> getMe(String backendUrl) async {
    if (_token == null) return null;
    final uri = Uri.parse('$backendUrl/api/auth/me');
    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_token',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data['success'] == true && data['user'] != null) {
        _currentUser = UserProfile.fromJson(data['user']);
        await _persistSession();
        return _currentUser;
      }
    }
    return _currentUser;
  }

  // Logout
  Future<void> logout() async {
    _token = null;
    _currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyUserData);
  }

  Future<void> _persistSession() async {
    final prefs = await SharedPreferences.getInstance();
    if (_token != null) {
      await prefs.setString(_keyToken, _token!);
    }
    if (_currentUser != null) {
      await prefs.setString(_keyUserData, jsonEncode(_currentUser!.toJson()));
    }
  }
}

final authService = AuthService();
