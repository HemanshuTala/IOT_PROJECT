import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../models/app_settings.dart';

class HuggingFaceResult {
  final bool success;
  final String text;
  final bool isModelLoading;

  const HuggingFaceResult({
    required this.success,
    required this.text,
    this.isModelLoading = false,
  });
}

class HuggingFaceService {
  final http.Client _client;

  HuggingFaceService({http.Client? client}) : _client = client ?? http.Client();

  Future<HuggingFaceResult> analyzeImage({
    required Uint8List imageBytes,
    required AppSettings settings,
    String? authToken,
  }) async {
    try {
      if (settings.hfMode == HfEndpointMode.backendMoondream) {
        return await _callBackendMoondream(
          imageBytes: imageBytes,
          settings: settings,
          authToken: authToken,
        );
      }

      final uri = Uri.tryParse(settings.hfUrl.trim());
      if (uri == null || !uri.hasScheme) {
        return const HuggingFaceResult(
          success: false,
          text: 'Invalid Hugging Face URL in settings.',
        );
      }

      final headers = <String, String>{};
      if (settings.hfToken.trim().isNotEmpty) {
        headers['Authorization'] = 'Bearer ${settings.hfToken.trim()}';
      }

      late http.Response response;
      if (settings.hfMode == HfEndpointMode.inferenceApi) {
        headers['Content-Type'] = 'image/jpeg';
        response = await _client
            .post(uri, headers: headers, body: imageBytes)
            .timeout(const Duration(seconds: 35));
      } else {
        headers['Content-Type'] = 'application/json';
        final b64 = base64Encode(imageBytes);
        response = await _client
            .post(
              uri,
              headers: headers,
              body: jsonEncode({
                'image': b64,
                'prompt':
                    'Describe what is ahead for a person walking, including doors, stairs, vehicles, or people.',
                'data': ['data:image/jpeg;base64,$b64'],
              }),
            )
            .timeout(const Duration(seconds: 35));
      }

      if (response.statusCode == 503) {
        return const HuggingFaceResult(
          success: false,
          isModelLoading: true,
          text:
              'Moondream1 is warming up on Hugging Face. Try again in a few seconds.',
        );
      }

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return HuggingFaceResult(
          success: false,
          text:
              'Model error (${response.statusCode}): ${_truncate(response.body)}',
        );
      }

      final extracted = _extractTextFromResponse(response.body);
      if (extracted.isEmpty) {
        return const HuggingFaceResult(
          success: false,
          text: 'Model returned an empty description.',
        );
      }

      return HuggingFaceResult(success: true, text: extracted);
    } catch (e) {
      return HuggingFaceResult(
        success: false,
        text: 'Failed to reach model: $e',
      );
    }
  }

  Future<HuggingFaceResult> _callBackendMoondream({
    required Uint8List imageBytes,
    required AppSettings settings,
    String? authToken,
  }) async {
    final base = settings.backendUrl.trim().replaceAll(RegExp(r'/$'), '');
    final uri = Uri.parse('$base/api/vision/describe');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (authToken != null && authToken.isNotEmpty)
        'Authorization': 'Bearer $authToken',
    };

    final response = await _client
        .post(
          uri,
          headers: headers,
          body: jsonEncode({
            'imageBase64': base64Encode(imageBytes),
            'prompt':
                'Describe what is ahead for a person walking, including doors, stairs, vehicles, or people.',
            if (settings.hfUrl.trim().isNotEmpty) 'hfUrl': settings.hfUrl.trim(),
            if (settings.hfToken.trim().isNotEmpty)
              'hfToken': settings.hfToken.trim(),
          }),
        )
        .timeout(const Duration(seconds: 40));

    if (response.statusCode == 503) {
      return const HuggingFaceResult(
        success: false,
        isModelLoading: true,
        text: 'Moondream1 is warming up. Please try again in a few seconds.',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return HuggingFaceResult(
        success: false,
        text: (decoded['error'] as String?) ?? 'Backend vision error',
      );
    }

    return HuggingFaceResult(
      success: true,
      text: (decoded['text'] as String?) ?? '',
    );
  }

  String _extractTextFromResponse(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return '';
    try {
      return _findText(jsonDecode(trimmed)).trim();
    } catch (_) {
      return trimmed;
    }
  }

  String _findText(dynamic node) {
    if (node is String) return node;
    if (node is List) {
      if (node.isEmpty) return '';
      if (node.first is Map && (node.first as Map).containsKey('label')) {
        final top = node.first as Map;
        final label = top['label']?.toString() ?? '';
        final score = top['score'];
        if (score is num) {
          return '$label (${(score * 100).toStringAsFixed(0)}%)';
        }
        return label;
      }
      return _findText(node.first);
    }
    if (node is Map) {
      for (final key in const [
        'generated_text',
        'caption',
        'description',
        'answer',
        'text',
        'result',
        'output',
        'data',
      ]) {
        if (node.containsKey(key) && node[key] != null) {
          final found = _findText(node[key]);
          if (found.isNotEmpty) return found;
        }
      }
    }
    return '';
  }

  String _truncate(String s) => s.length > 140 ? '${s.substring(0, 140)}...' : s;

  void dispose() {
    _client.close();
  }
}
