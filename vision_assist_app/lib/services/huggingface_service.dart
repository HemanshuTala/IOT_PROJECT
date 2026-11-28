import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../models/app_settings.dart';

class HuggingFaceResult {
  final bool success;
  final String text;
  final bool isModelLoading;
  final String latencyInfo;

  const HuggingFaceResult({
    required this.success,
    required this.text,
    this.isModelLoading = false,
    this.latencyInfo = '',
  });
}

class HuggingFaceService {
  static const _localVlmChannel =
      MethodChannel('com.iotglasses.vision_assist_app/local_vlm');
  static const _localVlmProgress =
      EventChannel('com.iotglasses.vision_assist_app/local_vlm_progress');

  final http.Client _client;

  HuggingFaceService({http.Client? client}) : _client = client ?? http.Client();

  static const _defaultPrompt =
      'Describe what is directly in front of the camera in 1 short sentence, focusing on obstacles, objects, people, doors, or stairs.';

  Future<bool> isLocalModelReady() async {
    try {
      final ready = await _localVlmChannel.invokeMethod<bool>('isModelReady');
      return ready == true;
    } catch (_) {
      return false;
    }
  }

  Stream<int> get localDownloadProgress => _localVlmProgress
      .receiveBroadcastStream()
      .map((event) => (event as num).toInt());

  Future<({bool ok, String message})> downloadLocalModel() async {
    try {
      final res = await _localVlmChannel
          .invokeMapMethod<String, dynamic>('downloadModel');
      return (
        ok: res?['ok'] == true,
        message: (res?['message'] as String?) ?? 'Download finished',
      );
    } catch (e) {
      return (ok: false, message: 'Download error: $e');
    }
  }

  Future<HuggingFaceResult> analyzeImage({
    required Uint8List imageBytes,
    required AppSettings settings,
    String? authToken,
  }) async {
    if (imageBytes.length < 500 ||
        imageBytes[0] != 0xFF ||
        imageBytes[1] != 0xD8) {
      return const HuggingFaceResult(
        success: false,
        text: 'Incomplete camera frame received, waiting for next frame.',
      );
    }

    try {
      if (settings.hfMode == HfEndpointMode.localLfm25Vl) {
        return await _callLocalLfm25Vl(imageBytes: imageBytes);
      }

      if (settings.hfMode == HfEndpointMode.moondreamSpace) {
        try {
          return await _callGradioMoondreamSpace(
            imageBytes: imageBytes,
            spaceUrl: settings.hfUrl,
            hfToken: settings.hfToken,
          );
        } catch (e) {
          // If phone has no internet (e.g. on ESP32-CAM Wi-Fi), fall back to USB-tunneled backend
          if (e.toString().contains('SocketException') ||
              e.toString().contains('Failed host lookup')) {
            return await _callBackendMoondream(
              imageBytes: imageBytes,
              settings: settings,
              authToken: authToken,
            );
          }
          rethrow;
        }
      }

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
                'prompt': _defaultPrompt,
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
              'Model is warming up on Hugging Face. Try again in a few seconds.',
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
      final err = e.toString();
      if (err.contains('SocketException') ||
          err.contains('Failed host lookup')) {
        return const HuggingFaceResult(
          success: false,
          text: 'No internet connection — retrying when online.',
        );
      }
      if (err.contains('TimeoutException')) {
        return const HuggingFaceResult(
          success: false,
          text: 'Model timed out — retrying next frame.',
        );
      }
      return HuggingFaceResult(
        success: false,
        text: 'Failed to reach model: $e',
      );
    }
  }

  Future<HuggingFaceResult> _callLocalLfm25Vl({
    required Uint8List imageBytes,
  }) async {
    final ready = await isLocalModelReady();
    if (!ready) {
      return const HuggingFaceResult(
        success: false,
        text: 'Offline LFM2.5-VL-450M not downloaded yet. Tap Download below.',
      );
    }
    final res = await _localVlmChannel.invokeMapMethod<String, dynamic>(
      'describeImage',
      {'bytes': imageBytes, 'prompt': _defaultPrompt},
    );
    final ok = res?['ok'] == true;
    final text = (res?['text'] as String?)?.trim() ?? '';
    final ms = (res?['ms'] as num?)?.toInt() ?? 0;
    return HuggingFaceResult(
      success: ok && text.isNotEmpty,
      text: text.isNotEmpty ? text : 'Local model returned empty text.',
      latencyInfo: 'OnDevice(LFM2.5-VL):${ms}ms',
    );
  }

  /// Calls the live Hugging Face Gradio Space (https://vikhyatk-moondream1.hf.space)
  /// directly from Flutter: /upload -> /queue/join -> /queue/data SSE stream.
  Future<HuggingFaceResult> _callGradioMoondreamSpace({
    required Uint8List imageBytes,
    required String spaceUrl,
    required String hfToken,
  }) async {
    final totalSw = Stopwatch()..start();
    final base = spaceUrl.trim().replaceAll(RegExp(r'/$'), '');
    final headers = <String, String>{};
    if (hfToken.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${hfToken.trim()}';
    }

    // 1. Upload image frame to Gradio Space
    final upSw = Stopwatch()..start();
    final uploadReq =
        http.MultipartRequest('POST', Uri.parse('$base/upload'));
    uploadReq.headers.addAll(headers);
    uploadReq.files.add(
      http.MultipartFile.fromBytes(
        'files',
        imageBytes,
        filename: 'frame.jpg',
      ),
    );
    final uploadStream =
        await _client.send(uploadReq).timeout(const Duration(seconds: 12));
    final uploadRes = await http.Response.fromStream(uploadStream);
    upSw.stop();
    if (uploadRes.statusCode < 200 || uploadRes.statusCode >= 300) {
      return HuggingFaceResult(
        success: false,
        text: 'Upload failed (${uploadRes.statusCode}): ${_truncate(uploadRes.body)}',
        latencyInfo: 'Upload ${upSw.elapsedMilliseconds}ms (err)',
      );
    }

    final uploadedList = jsonDecode(uploadRes.body) as List;
    if (uploadedList.isEmpty) {
      return const HuggingFaceResult(
        success: false,
        text: 'Space upload returned no file path.',
      );
    }
    final uploadedPath = uploadedList.first.toString();

    // 2. Join Gradio queue for /answer_question (fn_index: 0)
    final joinSw = Stopwatch()..start();
    final sessionHash =
        'va_${Random().nextInt(999999).toString().padLeft(6, '0')}';
    final joinRes = await _client
        .post(
          Uri.parse('$base/queue/join'),
          headers: {...headers, 'Content-Type': 'application/json'},
          body: jsonEncode({
            'data': [
              {
                'path': uploadedPath,
                'meta': {'_type': 'gradio.FileData'},
              },
              _defaultPrompt,
            ],
            'event_data': null,
            'fn_index': 0,
            'trigger_id': 1,
            'session_hash': sessionHash,
          }),
        )
        .timeout(const Duration(seconds: 12));
    joinSw.stop();

    if (joinRes.statusCode < 200 || joinRes.statusCode >= 300) {
      return HuggingFaceResult(
        success: false,
        text: 'Queue join failed (${joinRes.statusCode}): ${_truncate(joinRes.body)}',
        latencyInfo: 'Up ${upSw.elapsedMilliseconds}ms | Join ${joinSw.elapsedMilliseconds}ms (err)',
      );
    }

    // 3. Read SSE stream from /queue/data until process_completed
    final sseSw = Stopwatch()..start();
    final sseReq = http.Request(
      'GET',
      Uri.parse('$base/queue/data?session_hash=$sessionHash'),
    );
    sseReq.headers.addAll(headers);
    final sseStream =
        await _client.send(sseReq).timeout(const Duration(seconds: 20));

    String latestText = '';
    try {
      await for (final chunk in sseStream.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .timeout(const Duration(seconds: 22))) {
        if (!chunk.startsWith('data:')) continue;
        final jsonStr = chunk.substring(5).trim();
        if (jsonStr.isEmpty) continue;
        try {
          final msg = jsonDecode(jsonStr) as Map<String, dynamic>;
          final msgType = msg['msg'] as String?;
          final output = msg['output'] as Map<String, dynamic>?;
          final dataList = output?['data'] as List?;
          if (dataList != null && dataList.isNotEmpty) {
            final candidate = dataList.first?.toString().trim() ?? '';
            if (candidate.isNotEmpty && candidate != 'Encoding image...') {
              latestText = candidate;
            }
          }
          if (msgType == 'process_completed') {
            if (msg['success'] == false) {
              final err = output?['error']?.toString().trim();
              if (err != null && err.isNotEmpty) {
                return HuggingFaceResult(success: false, text: 'Model busy: $err');
              }
            }
            break;
          }
        } catch (_) {}
      }
    } on TimeoutException {
      if (latestText.isEmpty) {
        return const HuggingFaceResult(
          success: false,
          text: 'Model response timed out, retrying next frame.',
        );
      }
    }

    sseSw.stop();
    totalSw.stop();
    final timing =
        'Up:${upSw.elapsedMilliseconds}ms | Q:${joinSw.elapsedMilliseconds}ms | Gen:${sseSw.elapsedMilliseconds}ms | ModelTotal:${totalSw.elapsedMilliseconds}ms';

    if (latestText.isEmpty) {
      return HuggingFaceResult(
        success: false,
        text: 'Moondream1 Space returned no description.',
        latencyInfo: timing,
      );
    }

    // Trim verbose boilerplate so TTS gets straight to the point
    final concise = latestText
        .replaceFirst(RegExp(r'^(In the image,?\s*|The image shows\s*|This image shows\s*)', caseSensitive: false), '')
        .trim();
    return HuggingFaceResult(
      success: true,
      text: concise.isNotEmpty
          ? concise[0].toUpperCase() + concise.substring(1)
          : latestText,
      latencyInfo: timing,
    );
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
            'prompt': _defaultPrompt,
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
