import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../models/incident.dart';

class EmergencyService {
  final String backendUrl;

  EmergencyService({required this.backendUrl});

  /// Sends the Fall Emergency packet to MongoDB Atlas through Express backend
  Future<Incident?> reportFallEmergency({
    required String userName,
    required double latitude,
    required double longitude,
    required double accelMagnitude,
    required double gyroPitch,
    required double gyroRoll,
    required List<String> snapshotsBase64,
    String notes = "Sudden fall impact detected by IoT gyroscope sensor",
  }) async {
    final uri = Uri.parse('$backendUrl/api/emergency/fall-alert');

    try {
      final payload = {
        'user_name': userName,
        'latitude': latitude,
        'longitude': longitude,
        'accel_magnitude': accelMagnitude,
        'gyro_pitch': gyroPitch,
        'gyro_roll': gyroRoll,
        'images_base64': snapshotsBase64,
        'notes': notes,
      };

      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        if (data['incident'] != null) {
          return Incident.fromJson(data['incident']);
        }
      }
    } catch (e) {
      print("Emergency report error: $e");
    }
    return null;
  }

  /// Triggers a direct Phone Call to Caretaker/Parent
  static Future<bool> makeEmergencyCall(String phoneNumber) async {
    final cleanPhone = phoneNumber.replaceAll(' ', '');
    final Uri callUri = Uri(scheme: 'tel', path: cleanPhone);
    try {
      if (await canLaunchUrl(callUri)) {
        return await launchUrl(callUri);
      }
    } catch (e) {
      print("Emergency Call launch error: $e");
    }
    return false;
  }

  /// Sends an urgent SMS message with GPS Google Maps link to Caretaker
  static Future<bool> sendEmergencySms({
    required String phoneNumber,
    required String userName,
    required double latitude,
    required double longitude,
  }) async {
    final cleanPhone = phoneNumber.replaceAll(' ', '');
    final mapsLink = "https://maps.google.com/?q=$latitude,$longitude";
    final message = "🚨 EMERGENCY ALERT: $userName has suffered a FALL! Immediate assistance required. GPS Location: $mapsLink";

    final Uri smsUri = Uri(
      scheme: 'sms',
      path: cleanPhone,
      queryParameters: <String, String>{
        'body': message,
      },
    );

    try {
      if (await canLaunchUrl(smsUri)) {
        return await launchUrl(smsUri);
      }
    } catch (e) {
      print("Emergency SMS launch error: $e");
    }
    return false;
  }

  /// Fetches recent incidents from MongoDB Atlas for Caretaker
  Future<List<Incident>> fetchIncidents() async {
    final uri = Uri.parse('$backendUrl/api/emergency/incidents');
    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final list = data['incidents'] as List<dynamic>?;
        if (list != null) {
          return list.map((item) => Incident.fromJson(item)).toList();
        }
      }
    } catch (e) {
      print("Fetch incidents error: $e");
    }
    return [];
  }

  /// Updates incident status (ACKNOWLEDGED or RESOLVED)
  Future<bool> updateIncidentStatus(String incidentId, String status) async {
    final uri = Uri.parse('$backendUrl/api/emergency/incidents/$incidentId/status');
    try {
      final response = await http
          .patch(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'status': status}),
          )
          .timeout(const Duration(seconds: 6));
      return response.statusCode == 200;
    } catch (e) {
      print("Update incident status error: $e");
      return false;
    }
  }

  /// Trigger 1-Tap Emergency SOS via Twilio Cloud (Dispatches SMS & Voice Call)
  Future<bool> triggerTwilioSos({
    required String userName,
    required double latitude,
    required double longitude,
    String reason = "Emergency SOS button pressed",
    String? caretakerPhone,
  }) async {
    final uri = Uri.parse('$backendUrl/api/emergency/sos');
    try {
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'user_name': userName,
          'latitude': latitude,
          'longitude': longitude,
          'reason': reason,
          'caretaker_phone': caretakerPhone,
        }),
      );
      final data = jsonDecode(response.body);
      return response.statusCode == 201 && data['success'] == true;
    } catch (e) {
      print("Twilio SOS error: $e");
      return false;
    }
  }

  /// Send a test Twilio SMS from the app
  Future<Map<String, dynamic>> sendTwilioTestSms(String toPhone) async {
    final uri = Uri.parse('$backendUrl/api/emergency/twilio/test-sms');
    try {
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'to': toPhone}),
      );
      return jsonDecode(response.body);
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Place a test Twilio Voice Call from the app
  Future<Map<String, dynamic>> makeTwilioTestCall(String toPhone) async {
    final uri = Uri.parse('$backendUrl/api/emergency/twilio/test-call');
    try {
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'to': toPhone}),
      );
      return jsonDecode(response.body);
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Update Twilio config (Account SID & Twilio phone number) in backend
  Future<Map<String, dynamic>> updateTwilioConfig({
    required String accountSid,
    required String twilioPhoneNumber,
  }) async {
    final uri = Uri.parse('$backendUrl/api/emergency/twilio/config');
    try {
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'accountSid': accountSid,
          'twilioPhoneNumber': twilioPhoneNumber,
        }),
      );
      return jsonDecode(response.body);
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Get live Twilio service status from backend
  Future<Map<String, dynamic>> getTwilioStatus() async {
    final uri = Uri.parse('$backendUrl/api/emergency/twilio/status');
    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
    } catch (_) {}
    return {'success': false, 'twilio': {'isReady': false}};
  }
}
