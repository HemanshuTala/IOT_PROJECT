import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/user_profile.dart';

class ConnectionService {
  // Get or regenerate 6-digit pairing code for blind user
  Future<Map<String, dynamic>> getPairingCode({
    required String backendUrl,
    required String? token,
    bool regenerate = false,
  }) async {
    final uri = Uri.parse('$backendUrl/api/connection/pairing-code?regenerate=$regenerate');
    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data['success'] == true) {
      return {
        'pairingCode': data['pairingCode'] ?? '------',
        'expiresAt': data['expiresAt'],
        'userName': data['userName'] ?? 'User',
      };
    } else {
      throw Exception(data['error'] ?? 'Failed to retrieve pairing code');
    }
  }

  // Caretaker pairs with Child using 6-digit code
  Future<LinkedUser> pairWithChild({
    required String backendUrl,
    required String token,
    required String pairingCode,
  }) async {
    final uri = Uri.parse('$backendUrl/api/connection/pair');
    final response = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'pairingCode': pairingCode.trim().toUpperCase(),
      }),
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data['success'] == true) {
      return LinkedUser.fromJson(data['child']);
    } else {
      throw Exception(data['error'] ?? 'Failed to pair with code. Please verify.');
    }
  }

  // Caretaker fetches all linked children
  Future<List<LinkedUser>> getMyChildren({
    required String backendUrl,
    required String token,
  }) async {
    final uri = Uri.parse('$backendUrl/api/connection/my-children');
    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data['success'] == true) {
      final list = data['children'] as List? ?? [];
      return list.map((item) => LinkedUser.fromJson(item)).toList();
    } else {
      return [];
    }
  }

  // Blind user fetches linked caretakers
  Future<List<Map<String, dynamic>>> getMyCaretakers({
    required String backendUrl,
    required String token,
  }) async {
    final uri = Uri.parse('$backendUrl/api/connection/my-caretakers');
    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data['success'] == true) {
      final list = data['caretakers'] as List? ?? [];
      return list.cast<Map<String, dynamic>>();
    } else {
      return [];
    }
  }

  // Select active child to view in caretaker dashboard
  Future<void> selectActiveChild({
    required String backendUrl,
    required String token,
    required String childId,
  }) async {
    final uri = Uri.parse('$backendUrl/api/caretaker/select-child');
    await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'childId': childId}),
    );
  }

  // Fetch all parents/guardians linked to a child (Multi-Parent Support)
  Future<List<Map<String, dynamic>>> getFamilyCircle({
    required String backendUrl,
    required String childId,
    String? token,
  }) async {
    try {
      final uri = Uri.parse('$backendUrl/api/connection/family-circle/$childId');
      final response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final list = data['guardians'] as List<dynamic>?;
        if (list != null) {
          return list.map((e) => Map<String, dynamic>.from(e)).toList();
        }
      }
    } catch (_) {}
    return [];
  }

  // Push live telemetry from goggles / child
  Future<void> pingTelemetry({
    required String backendUrl,
    required String token,
    required double latitude,
    required double longitude,
    required int batteryLevel,
    String sensorStatus = 'ACTIVE',
  }) async {
    try {
      final uri = Uri.parse('$backendUrl/api/connection/ping-telemetry');
      await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'latitude': latitude,
          'longitude': longitude,
          'batteryLevel': batteryLevel,
          'sensorStatus': sensorStatus,
        }),
      );
    } catch (_) {}
  }
}

final connectionService = ConnectionService();
