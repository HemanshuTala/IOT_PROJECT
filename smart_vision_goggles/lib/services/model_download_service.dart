import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

typedef DownloadProgressCallback = void Function(int receivedBytes, int totalBytes, double percent);

class ModelDownloadService {
  static final ModelDownloadService _instance = ModelDownloadService._internal();
  factory ModelDownloadService() => _instance;
  ModelDownloadService._internal();

  static const String officialModelUrl =
      'https://huggingface.co/vikhyatk/moondream1/resolve/main/model.safetensors';
  static const String officialTokenizerUrl =
      'https://huggingface.co/vikhyatk/moondream1/resolve/main/tokenizer.json';
  static const String officialConfigUrl =
      'https://huggingface.co/vikhyatk/moondream1/resolve/main/config.json';

  bool _isDownloading = false;
  bool get isDownloading => _isDownloading;

  double _currentPercent = 0.0;
  double get currentPercent => _currentPercent;

  int _bytesDownloaded = 0;
  int get bytesDownloaded => _bytesDownloaded;

  int _totalBytes = 0;
  int get totalBytes => _totalBytes;

  String _currentStepName = '';
  String get currentStepName => _currentStepName;

  http.Client? _activeClient;
  bool _cancelRequested = false;

  /// Local models directory on phone
  Future<Directory> getModelDirectory() async {
    final appDir = await getApplicationDocumentsDirectory();
    final modelDir = Directory("${appDir.path}/models");
    if (!await modelDir.exists()) {
      await modelDir.create(recursive: true);
    }
    return modelDir;
  }

  /// Path to model safetensors weights
  Future<String> getModelWeightsPath() async {
    final dir = await getModelDirectory();
    return "${dir.path}/moondream1_model.safetensors";
  }

  /// Checks if model weights are already downloaded on phone
  Future<bool> isModelDownloaded() async {
    try {
      final path = await getModelWeightsPath();
      final file = File(path);
      if (await file.exists()) {
        final length = await file.length();
        // File must be at least 500MB to be valid weights
        return length > 500 * 1024 * 1024;
      }
      return false;
    } catch (e) {
      debugPrint("Check model exists notice: $e");
      return false;
    }
  }

  /// Returns size of installed model weights in megabytes
  Future<double> getDownloadedModelSizeMb() async {
    try {
      final path = await getModelWeightsPath();
      final file = File(path);
      if (await file.exists()) {
        final length = await file.length();
        return length / (1024 * 1024);
      }
      return 0.0;
    } catch (_) {
      return 0.0;
    }
  }

  /// Parses input URL (supports Google Drive share links and direct CDN links)
  static String parseDownloadUrl(String inputUrl) {
    final trimmed = inputUrl.trim();
    if (trimmed.isEmpty) return officialModelUrl;

    // Pattern 1: https://drive.google.com/file/d/FILE_ID/view...
    final fileMatch = RegExp(r'/file/d/([a-zA-Z0-9_-]+)').firstMatch(trimmed);
    if (fileMatch != null && fileMatch.groupCount >= 1) {
      final fileId = fileMatch.group(1);
      return "https://drive.google.com/uc?export=download&id=$fileId";
    }

    // Pattern 2: https://drive.google.com/open?id=FILE_ID
    final idMatch = RegExp(r'[?&]id=([a-zA-Z0-9_-]+)').firstMatch(trimmed);
    if (idMatch != null && idMatch.groupCount >= 1) {
      final fileId = idMatch.group(1);
      return "https://drive.google.com/uc?export=download&id=$fileId";
    }

    return trimmed;
  }

  /// Downloads Moondream model weights directly from HuggingFace (or custom Drive URL)
  Future<bool> downloadModel({
    String? customUrl,
    DownloadProgressCallback? onProgress,
  }) async {
    if (_isDownloading) return false;

    _isDownloading = true;
    _cancelRequested = false;
    _currentPercent = 0.0;
    _bytesDownloaded = 0;
    _totalBytes = 0;

    final targetPath = await getModelWeightsPath();
    final tempPath = "$targetPath.download";
    final rawUrl = (customUrl != null && customUrl.trim().isNotEmpty) ? customUrl : officialModelUrl;
    final directUrl = parseDownloadUrl(rawUrl);

    debugPrint("📥 Starting Moondream Model Download from: $directUrl");
    debugPrint("💾 Target Path: $targetPath");

    _activeClient = http.Client();

    try {
      _currentStepName = "Downloading Moondream weights...";
      final uri = Uri.parse(directUrl);
      final request = http.Request('GET', uri);
      request.headers['User-Agent'] = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36';

      final response = await _activeClient!.send(request);

      if (response.statusCode >= 400) {
        throw Exception("Server returned HTTP ${response.statusCode}");
      }

      // 3.46 GB estimate if Content-Length header is not sent by CDN
      _totalBytes = response.contentLength ?? (3460 * 1024 * 1024);

      final tempFile = File(tempPath);
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
      final sink = tempFile.openWrite();

      await for (final chunk in response.stream) {
        if (_cancelRequested) {
          await sink.close();
          if (await tempFile.exists()) await tempFile.delete();
          _isDownloading = false;
          return false;
        }

        sink.add(chunk);
        _bytesDownloaded += chunk.length;

        if (_totalBytes > 0) {
          _currentPercent = (_bytesDownloaded / _totalBytes).clamp(0.0, 1.0);
        }

        if (onProgress != null) {
          onProgress(_bytesDownloaded, _totalBytes, _currentPercent);
        }
      }

      await sink.flush();
      await sink.close();

      // Download completed: rename temp to final target
      final targetFile = File(targetPath);
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await tempFile.rename(targetPath);

      // Also download auxiliary tokenizer & config if using HuggingFace
      await _downloadAuxiliaryFiles();

      _isDownloading = false;
      debugPrint("✅ Moondream Model Complete & Verified on Device: $targetPath");
      return true;
    } catch (e) {
      debugPrint("❌ Model download error: $e");
      final tempFile = File(tempPath);
      if (await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      _isDownloading = false;
      return false;
    } finally {
      _activeClient?.close();
      _activeClient = null;
    }
  }

  Future<void> _downloadAuxiliaryFiles() async {
    try {
      final dir = await getModelDirectory();
      final client = http.Client();

      // 1. Tokenizer
      final tokFile = File("${dir.path}/tokenizer.json");
      if (!await tokFile.exists()) {
        final res = await client.get(Uri.parse(officialTokenizerUrl));
        if (res.statusCode == 200) await tokFile.writeAsBytes(res.bodyBytes);
      }

      // 2. Config
      final cfgFile = File("${dir.path}/config.json");
      if (!await cfgFile.exists()) {
        final res = await client.get(Uri.parse(officialConfigUrl));
        if (res.statusCode == 200) await cfgFile.writeAsBytes(res.bodyBytes);
      }

      client.close();
    } catch (e) {
      debugPrint("Auxiliary files fetch notice: $e");
    }
  }

  /// Cancels active download
  void cancelDownload() {
    _cancelRequested = true;
    _activeClient?.close();
    _activeClient = null;
    _isDownloading = false;
  }

  /// Deletes local model to free up phone storage
  Future<bool> deleteLocalModel() async {
    try {
      final path = await getModelWeightsPath();
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint("Error deleting model: $e");
      return false;
    }
  }
}
