import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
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
  final http.Client _client;

  // Keep-warm: fire a tiny GET to each Space every 45 s so they never go cold.
  Timer? _warmTimer;
  static const _moondreamBase = 'https://vikhyatk-moondream1.hf.space';
  static const _florence2Base =
      'https://prithivmlmods-florence-2-image-caption.hf.space/gradio_api';
  static const _blip2Base = 'https://hysts-blip2.hf.space/gradio_api';

  HuggingFaceService({http.Client? client}) : _client = client ?? http.Client() {
    _startWarmPing();
  }

  void _startWarmPing() {
    _warmTimer?.cancel();
    _warmTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      // Fire-and-forget HEAD requests to keep all three Spaces warm.
      for (final url in [
        '$_moondreamBase/',
        '$_florence2Base/info',
        '$_blip2Base/info',
      ]) {
        _client
            .head(Uri.parse(url))
            .timeout(const Duration(seconds: 6))
            .catchError((_) => http.Response('', 0));
      }
    });
  }

  static const _defaultPrompt =
      'Briefly describe what is directly ahead in the scene, including any people, objects, furniture, or clear path and where they are (left, right, or center). Describe only what is clearly visible.';

  /// Formats any model output into 1 short, eye-level sentence for TTS.
  String _formatForBlindUser(String raw, {bool addAheadPrefix = false}) {
    var concise = raw
        .replaceFirst(
            RegExp(
                r'^(In the image,?\s*|The image shows\s*|This image shows\s*|'
                r'The image captures\s*|This image captures\s*|'
                r'In this photo,?\s*|The photo shows\s*|'
                r'A view of\s*|Looking at\s*)',
                caseSensitive: false),
            '')
        .trim();

    final sentenceEnd = concise.indexOf(RegExp(r'[.!?](\s|$)'));
    if (sentenceEnd > 0) {
      concise = concise.substring(0, sentenceEnd + 1).trim();
    }
    if (concise.length > 160) {
      final cut = concise.lastIndexOf(' ', 157);
      concise = '${concise.substring(0, cut > 40 ? cut : 157).trim()}...';
    }
    if (concise.isEmpty) return raw.trim();

    if (addAheadPrefix &&
        !RegExp(r'^(Ahead|In front|To your|On your|Clear)',
                caseSensitive: false)
            .hasMatch(concise)) {
      final lowerFirst = concise[0].toLowerCase() + concise.substring(1);
      return 'Ahead: $lowerFirst';
    }
    return concise[0].toUpperCase() + concise.substring(1);
  }

  // ─── PUBLIC API ───────────────────────────────────────────────────────────

  /// Races all three Spaces in parallel and returns whichever succeeds first.
  /// Falls back to the Render backend only on network-level error.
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
        text: 'Incomplete camera frame, waiting for next.',
      );
    }

    try {
      if (settings.hfMode == HfEndpointMode.moondreamSpace) {
        return await _raceAllModels(
          imageBytes: imageBytes,
          hfToken: settings.hfToken,
          settings: settings,
          authToken: authToken,
        );
      }

      if (settings.hfMode == HfEndpointMode.backendMoondream) {
        return await _callBackendMoondream(
          imageBytes: imageBytes,
          settings: settings,
          authToken: authToken,
        );
      }

      // Legacy inference API / custom URL path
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
      if (settings.hfMode == HfEndpointMode.inferenceApi) {
        headers['Content-Type'] = 'image/jpeg';
        final res = await _client
            .post(uri, headers: headers, body: imageBytes)
            .timeout(const Duration(seconds: 35));
        if (res.statusCode == 503) {
          return const HuggingFaceResult(
              success: false, isModelLoading: true, text: 'Model warming up.');
        }
        if (res.statusCode < 200 || res.statusCode >= 300) {
          return HuggingFaceResult(
              success: false, text: 'Model error (${res.statusCode})');
        }
        final extracted = _extractTextFromResponse(res.body);
        return HuggingFaceResult(
            success: extracted.isNotEmpty, text: extracted);
      } else {
        headers['Content-Type'] = 'application/json';
        final b64 = base64Encode(imageBytes);
        final res = await _client
            .post(uri,
                headers: headers,
                body: jsonEncode({
                  'image': b64,
                  'prompt': _defaultPrompt,
                  'data': ['data:image/jpeg;base64,$b64'],
                }))
            .timeout(const Duration(seconds: 35));
        final extracted = _extractTextFromResponse(res.body);
        return HuggingFaceResult(
            success: extracted.isNotEmpty, text: extracted);
      }
    } catch (e) {
      final err = e.toString();
      if (err.contains('SocketException') ||
          err.contains('Failed host lookup')) {
        return const HuggingFaceResult(
            success: false, text: 'No internet connection.');
      }
      if (err.contains('TimeoutException')) {
        return const HuggingFaceResult(
            success: false, text: 'Model timed out — retrying.');
      }
      return HuggingFaceResult(success: false, text: 'Error: $e');
    }
  }

  // ─── PARALLEL RACE ────────────────────────────────────────────────────────

  /// Launches Moondream1, Florence-2, and BLIP-2 simultaneously.
  /// Whichever returns a valid result first wins; the others are cancelled.
  Future<HuggingFaceResult> _raceAllModels({
    required Uint8List imageBytes,
    required String hfToken,
    required AppSettings settings,
    String? authToken,
  }) async {
    final completer = Completer<HuggingFaceResult>();
    int pending = 3;
    HuggingFaceResult? lastFail;

    void onResult(HuggingFaceResult r) {
      if (completer.isCompleted) return;
      if (r.success) {
        completer.complete(r);
      } else {
        lastFail = r;
        pending--;
        if (pending == 0) {
          // All three failed — try backend as last resort
          _callBackendMoondream(
            imageBytes: imageBytes,
            settings: settings,
            authToken: authToken,
          ).then((r2) {
            if (!completer.isCompleted) {
              completer.complete(r2.success ? r2 : (lastFail!));
            }
          }).catchError((_) {
            if (!completer.isCompleted) completer.complete(lastFail!);
          });
        }
      }
    }

    _callGradioMoondreamSpace(
      imageBytes: imageBytes,
      spaceUrl: settings.hfUrl,
      hfToken: hfToken,
    ).then(onResult).catchError((e) => onResult(HuggingFaceResult(
        success: false, text: 'Moondream error: $e')));

    _callFlorence2Space(imageBytes: imageBytes, hfToken: hfToken)
        .then(onResult)
        .catchError((e) => onResult(HuggingFaceResult(
            success: false, text: 'Florence2 error: $e')));

    _callBlip2Space(imageBytes: imageBytes, hfToken: hfToken)
        .then(onResult)
        .catchError((e) => onResult(HuggingFaceResult(
            success: false, text: 'BLIP2 error: $e')));

    return completer.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () => lastFail ??
          const HuggingFaceResult(
              success: false, text: 'All models timed out.'),
    );
  }

  // ─── MOONDREAM1 ───────────────────────────────────────────────────────────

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

    // 1. Upload
    final upSw = Stopwatch()..start();
    final uploadReq =
        http.MultipartRequest('POST', Uri.parse('$base/upload'));
    uploadReq.headers.addAll(headers);
    uploadReq.files.add(http.MultipartFile.fromBytes(
        'files', imageBytes,
        filename: 'frame.jpg'));
    final uploadStream =
        await _client.send(uploadReq).timeout(const Duration(seconds: 10));
    final uploadRes = await http.Response.fromStream(uploadStream);
    upSw.stop();
    if (uploadRes.statusCode < 200 || uploadRes.statusCode >= 300) {
      return HuggingFaceResult(
        success: false,
        text: 'Upload failed (${uploadRes.statusCode})',
        latencyInfo: 'Up ${upSw.elapsedMilliseconds}ms (err)',
      );
    }

    final uploadedList = jsonDecode(uploadRes.body) as List;
    if (uploadedList.isEmpty) {
      return const HuggingFaceResult(
          success: false, text: 'Space upload returned no file path.');
    }
    final uploadedPath = uploadedList.first.toString();

    // 2. Queue join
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
        .timeout(const Duration(seconds: 10));
    joinSw.stop();

    if (joinRes.statusCode < 200 || joinRes.statusCode >= 300) {
      return HuggingFaceResult(
        success: false,
        text: 'Queue join failed (${joinRes.statusCode}): ${_truncate(joinRes.body)}',
        latencyInfo:
            'Up ${upSw.elapsedMilliseconds}ms | Join ${joinSw.elapsedMilliseconds}ms (err)',
      );
    }

    // 3. SSE stream
    final sseSw = Stopwatch()..start();
    final sseReq = http.Request(
        'GET', Uri.parse('$base/queue/data?session_hash=$sessionHash'));
    sseReq.headers.addAll(headers);
    final sseStream =
        await _client.send(sseReq).timeout(const Duration(seconds: 20));

    String latestText = '';
    try {
      await for (final chunk in sseStream.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .timeout(const Duration(seconds: 20))) {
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
                return HuggingFaceResult(
                    success: false, text: 'Model busy: $err');
              }
            }
            break;
          }
        } catch (_) {}
      }
    } on TimeoutException {
      if (latestText.isEmpty) {
        return const HuggingFaceResult(
            success: false, text: 'Moondream timed out.');
      }
    }

    sseSw.stop();
    totalSw.stop();
    final timing =
        'Up:${upSw.elapsedMilliseconds}ms | Q:${joinSw.elapsedMilliseconds}ms | Gen:${sseSw.elapsedMilliseconds}ms | ModelTotal:${totalSw.elapsedMilliseconds}ms';

    if (latestText.isEmpty) {
      return HuggingFaceResult(
          success: false,
          text: 'Moondream returned no description.',
          latencyInfo: timing);
    }

    return HuggingFaceResult(
      success: true,
      text: _formatForBlindUser(latestText),
      latencyInfo: timing,
    );
  }

  // ─── FLORENCE-2 ───────────────────────────────────────────────────────────

  Future<HuggingFaceResult> _callFlorence2Space({
    required Uint8List imageBytes,
    String hfToken = '',
  }) async {
    final headers = <String, String>{};
    if (hfToken.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${hfToken.trim()}';
    }
    final totalSw = Stopwatch()..start();

    // Upload
    final upSw = Stopwatch()..start();
    final uploadReq =
        http.MultipartRequest('POST', Uri.parse('$_florence2Base/upload'));
    uploadReq.headers.addAll(headers);
    uploadReq.files.add(http.MultipartFile.fromBytes(
        'files', imageBytes,
        filename: 'frame.jpg'));
    final uploadStream =
        await _client.send(uploadReq).timeout(const Duration(seconds: 10));
    final uploadRes = await http.Response.fromStream(uploadStream);
    upSw.stop();
    if (uploadRes.statusCode < 200 || uploadRes.statusCode >= 300) {
      return const HuggingFaceResult(
          success: false, text: 'Florence-2 upload failed.');
    }
    final uploadedList = jsonDecode(uploadRes.body) as List;
    if (uploadedList.isEmpty) {
      return const HuggingFaceResult(
          success: false, text: 'Florence-2 upload empty.');
    }

    // Call
    final callSw = Stopwatch()..start();
    final callRes = await _client
        .post(
          Uri.parse('$_florence2Base/call/describe_image'),
          headers: {...headers, 'Content-Type': 'application/json'},
          body: jsonEncode({
            'data': [
              {
                'path': uploadedList.first.toString(),
                'meta': {'_type': 'gradio.FileData'},
              },
              'Florence-2-base',
            ],
          }),
        )
        .timeout(const Duration(seconds: 10));
    callSw.stop();
    if (callRes.statusCode < 200 || callRes.statusCode >= 300) {
      return const HuggingFaceResult(
          success: false, text: 'Florence-2 call failed.');
    }
    final eventId =
        (jsonDecode(callRes.body) as Map<String, dynamic>)['event_id']
            ?.toString();
    if (eventId == null || eventId.isEmpty) {
      return const HuggingFaceResult(
          success: false, text: 'Florence-2 no event_id.');
    }

    // Poll result
    final genSw = Stopwatch()..start();
    final sseRes = await _client
        .get(Uri.parse('$_florence2Base/call/describe_image/$eventId'),
            headers: headers)
        .timeout(const Duration(seconds: 22));
    genSw.stop();
    totalSw.stop();

    String extracted = '';
    for (final line in const LineSplitter().convert(sseRes.body)) {
      if (!line.startsWith('data:')) continue;
      final payload = line.substring(5).trim();
      try {
        final decoded = jsonDecode(payload);
        if (decoded is List && decoded.isNotEmpty) {
          extracted = decoded.first.toString().trim();
        }
      } catch (_) {}
    }
    if (extracted.isEmpty) {
      return const HuggingFaceResult(
          success: false, text: 'Florence-2 returned no description.');
    }

    return HuggingFaceResult(
      success: true,
      text: _formatForBlindUser(extracted, addAheadPrefix: true),
      latencyInfo:
          'F2 Up:${upSw.elapsedMilliseconds}ms | Gen:${genSw.elapsedMilliseconds}ms | Total:${totalSw.elapsedMilliseconds}ms',
    );
  }

  // ─── BLIP-2 ───────────────────────────────────────────────────────────────

  Future<HuggingFaceResult> _callBlip2Space({
    required Uint8List imageBytes,
    String hfToken = '',
  }) async {
    final headers = <String, String>{};
    if (hfToken.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${hfToken.trim()}';
    }
    final totalSw = Stopwatch()..start();

    // Upload
    final upSw = Stopwatch()..start();
    final uploadReq =
        http.MultipartRequest('POST', Uri.parse('$_blip2Base/upload'));
    uploadReq.headers.addAll(headers);
    uploadReq.files.add(http.MultipartFile.fromBytes(
        'files', imageBytes,
        filename: 'frame.jpg'));
    final uploadStream =
        await _client.send(uploadReq).timeout(const Duration(seconds: 10));
    final uploadRes = await http.Response.fromStream(uploadStream);
    upSw.stop();
    if (uploadRes.statusCode < 200 || uploadRes.statusCode >= 300) {
      return const HuggingFaceResult(
          success: false, text: 'BLIP2 upload failed.');
    }
    final uploadedList = jsonDecode(uploadRes.body) as List;
    if (uploadedList.isEmpty) {
      return const HuggingFaceResult(success: false, text: 'BLIP2 empty.');
    }

    // Call
    final callSw = Stopwatch()..start();
    final callRes = await _client
        .post(
          Uri.parse('$_blip2Base/call/caption'),
          headers: {...headers, 'Content-Type': 'application/json'},
          body: jsonEncode({
            'data': [
              {
                'path': uploadedList.first.toString(),
                'meta': {'_type': 'gradio.FileData'},
              },
              'Beam search',
              1.0,
              1.0,
              1.5,
              50,
              1,
              5,
              0.9,
            ],
          }),
        )
        .timeout(const Duration(seconds: 10));
    callSw.stop();
    if (callRes.statusCode < 200 || callRes.statusCode >= 300) {
      return const HuggingFaceResult(success: false, text: 'BLIP2 call failed.');
    }
    final eventId =
        (jsonDecode(callRes.body) as Map<String, dynamic>)['event_id']
            ?.toString();
    if (eventId == null || eventId.isEmpty) {
      return const HuggingFaceResult(
          success: false, text: 'BLIP2 no event_id.');
    }

    // Poll result
    final genSw = Stopwatch()..start();
    final sseRes = await _client
        .get(Uri.parse('$_blip2Base/call/caption/$eventId'), headers: headers)
        .timeout(const Duration(seconds: 20));
    genSw.stop();
    totalSw.stop();

    String extracted = '';
    for (final line in const LineSplitter().convert(sseRes.body)) {
      if (!line.startsWith('data:')) continue;
      final payload = line.substring(5).trim();
      try {
        final decoded = jsonDecode(payload);
        if (decoded is List && decoded.isNotEmpty) {
          extracted = decoded.first.toString().trim();
        }
      } catch (_) {}
    }
    if (extracted.isEmpty) {
      return const HuggingFaceResult(
          success: false, text: 'BLIP2 no description.');
    }
    return HuggingFaceResult(
      success: true,
      text: _formatForBlindUser(extracted, addAheadPrefix: true),
      latencyInfo:
          'BLIP2 Up:${upSw.elapsedMilliseconds}ms | Gen:${genSw.elapsedMilliseconds}ms | Total:${totalSw.elapsedMilliseconds}ms',
    );
  }

  // ─── RENDER BACKEND FALLBACK ──────────────────────────────────────────────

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
          text: 'Moondream warming up. Try again shortly.');
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return HuggingFaceResult(
          success: false,
          text: (decoded['error'] as String?) ?? 'Backend vision error');
    }
    return HuggingFaceResult(
        success: true, text: (decoded['text'] as String?) ?? '');
  }

  // ─── HELPERS ──────────────────────────────────────────────────────────────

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
        if (score is num) return '$label (${(score * 100).toStringAsFixed(0)}%)';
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

  String _truncate(String s) =>
      s.length > 140 ? '${s.substring(0, 140)}...' : s;

  void dispose() {
    _warmTimer?.cancel();
    _client.close();
  }
}
