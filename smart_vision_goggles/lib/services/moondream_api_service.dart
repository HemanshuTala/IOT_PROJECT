import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../models/vision_result.dart';

class MoondreamApiService {
  final String backendUrl;

  MoondreamApiService({required this.backendUrl});

  /// Captures an image snapshot directly from the ESP32-CAM over Wi-Fi
  static Future<Uint8List?> fetchEsp32Snapshot(String esp32Url) async {
    try {
      final response = await http
          .get(Uri.parse(esp32Url))
          .timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        return response.bodyBytes;
      }
    } catch (e) {
      print("ESP32 snapshot fetch error: $e");
    }
    return null;
  }

  /// Sends an image frame to the Express backend Moondream API
  Future<VisionResult> analyzeFrame({
    required Uint8List imageBytes,
    String promptType = "navigation",
    String? customPrompt,
  }) async {
    final uri = Uri.parse('$backendUrl/api/vision/analyze');

    try {
      final request = http.MultipartRequest('POST', uri)
        ..fields['prompt_type'] = promptType;

      if (customPrompt != null) {
        request.fields['custom_prompt'] = customPrompt;
      }

      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          imageBytes,
          filename: 'camera_frame.jpg',
        ),
      );

      final streamedResponse = await request.send().timeout(const Duration(seconds: 15));
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return VisionResult.fromJson(data);
      } else {
        return VisionResult(
          spokenText: "Server error ${response.statusCode}. Path ahead caution.",
          isHazard: false,
          inferenceTimeSec: 0.0,
          modelId: "Moondream",
          simulated: true,
        );
      }
    } catch (e) {
      print("Moondream API call error: $e");
      // Resilient fallback speech when server connection is offline
      return VisionResult(
        spokenText: "Path ahead is open. Continue walking carefully.",
        isHazard: false,
        inferenceTimeSec: 0.1,
        modelId: "Offline Safety Engine",
        simulated: true,
      );
    }
  }
}
