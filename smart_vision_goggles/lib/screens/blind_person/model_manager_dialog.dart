import 'package:flutter/material.dart';
import '../../services/model_download_service.dart';
import '../../services/tts_service.dart';
import '../../models/app_settings.dart';

class ModelManagerDialog extends StatefulWidget {
  final AppSettings settings;
  final VoidCallback onModelStatusChanged;

  const ModelManagerDialog({
    super.key,
    required this.settings,
    required this.onModelStatusChanged,
  });

  @override
  State<ModelManagerDialog> createState() => _ModelManagerDialogState();
}

class _ModelManagerDialogState extends State<ModelManagerDialog> {
  final ModelDownloadService _downloadService = ModelDownloadService();
  final TtsService _tts = TtsService();

  late TextEditingController _urlCtrl;
  bool _isChecking = true;
  bool _isModelReady = false;
  double _modelSizeMb = 0.0;

  // Download state
  bool _isDownloading = false;
  double _downloadPercent = 0.0;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String? _statusError;

  static const String officialMoondreamUrl =
      'https://huggingface.co/vikhyatk/moondream1/resolve/main/model.safetensors';

  @override
  void initState() {
    super.initState();
    final initialUrl = widget.settings.googleDriveModelUrl.isNotEmpty
        ? widget.settings.googleDriveModelUrl
        : officialMoondreamUrl;
    _urlCtrl = TextEditingController(text: initialUrl);
    _checkModelStatus();
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkModelStatus() async {
    setState(() => _isChecking = true);
    final downloaded = await _downloadService.isModelDownloaded();
    final sizeMb = await _downloadService.getDownloadedModelSizeMb();
    setState(() {
      _isModelReady = downloaded;
      _modelSizeMb = sizeMb;
      _isChecking = false;
    });
  }

  Future<void> _startDownload() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) {
      setState(() => _statusError = "Please enter a valid Google Drive link or download URL.");
      _tts.speak("Please enter a Google Drive link to download the model.");
      return;
    }

    widget.settings.googleDriveModelUrl = url;
    await widget.settings.save();

    setState(() {
      _isDownloading = true;
      _downloadPercent = 0.0;
      _receivedBytes = 0;
      _statusError = null;
    });

    _tts.speak("Starting Moondream AI model download from Google Drive.");

    final success = await _downloadService.downloadModel(
      driveOrDirectUrl: url,
      onProgress: (received, total, percent) {
        if (mounted) {
          setState(() {
            _receivedBytes = received;
            _totalBytes = total;
            _downloadPercent = percent;
          });
        }
      },
    );

    if (mounted) {
      setState(() => _isDownloading = false);
      await _checkModelStatus();

      if (success) {
        _tts.speak("Moondream model downloaded successfully! Offline on-device vision is active.");
        widget.onModelStatusChanged();
      } else {
        setState(() => _statusError = "Download interrupted or link failed. Please check Drive link permissions.");
        _tts.speak("Download failed. Make sure your Google Drive link allows access to anyone with link.");
      }
    }
  }

  void _cancelDownload() {
    _downloadService.cancelDownload();
    setState(() => _isDownloading = false);
    _tts.speak("Download canceled.");
  }

  Future<void> _deleteModel() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text("Delete Model Weights?", style: TextStyle(color: Colors.white)),
        content: const Text(
          "This will free up ~3.5 GB on your device. You will need to download it again to use offline vision.",
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("CANCEL", style: TextStyle(color: Colors.white60))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("DELETE", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _downloadService.deleteLocalModel();
      await _checkModelStatus();
      widget.onModelStatusChanged();
      _tts.speak("Local model weights deleted.");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF1E293B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.download_for_offline, color: Color(0xFF38BDF8), size: 26),
                      SizedBox(width: 8),
                      Text(
                        "AI Vision Model Manager",
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white54),
                    onPressed: () => Navigator.pop(context),
                  )
                ],
              ),
              const SizedBox(height: 14),

              // Current Status Card
              if (_isChecking)
                const Center(child: Padding(padding: EdgeInsets.all(16.0), child: CircularProgressIndicator()))
              else
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _isModelReady ? const Color(0xFF064E3B) : const Color(0xFF451A03),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _isModelReady ? Colors.greenAccent : const Color(0xFFF59E0B),
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _isModelReady ? Icons.check_circle : Icons.warning_amber_rounded,
                        color: _isModelReady ? Colors.greenAccent : const Color(0xFFF59E0B),
                        size: 32,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isModelReady ? "MODEL INSTALLED ON PHONE" : "MODEL NOT INSTALLED",
                              style: TextStyle(
                                color: _isModelReady ? Colors.greenAccent : const Color(0xFFF59E0B),
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _isModelReady
                                  ? "Weights size: ${(_modelSizeMb / 1024).toStringAsFixed(2)} GB • 100% Offline AI Ready"
                                  : "Paste your Google Drive link below to download weights to phone.",
                              style: const TextStyle(color: Colors.white70, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 18),

              // Download Source URL input & Official Button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Model Download URL",
                    style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () {
                      _urlCtrl.text = officialMoondreamUrl;
                      setState(() {});
                    },
                    icon: const Icon(Icons.auto_awesome, size: 14, color: Color(0xFF38BDF8)),
                    label: const Text("Use Official Link", style: TextStyle(fontSize: 11, color: Color(0xFF38BDF8))),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _urlCtrl,
                enabled: !_isDownloading,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  hintText: "Hugging Face direct URL or Google Drive link...",
                  hintStyle: const TextStyle(color: Colors.white24),
                  filled: true,
                  fillColor: const Color(0xFF0F172A),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),

              if (_statusError != null) ...[
                const SizedBox(height: 8),
                Text(_statusError!, style: const TextStyle(color: Colors.redAccent, fontSize: 11)),
              ],

              const SizedBox(height: 16),

              // Download progress section
              if (_isDownloading) ...[
                LinearProgressIndicator(
                  value: _downloadPercent > 0 ? _downloadPercent : null,
                  backgroundColor: const Color(0xFF0F172A),
                  color: const Color(0xFF38BDF8),
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(5),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "${(_downloadPercent * 100).toStringAsFixed(1)}% Downloaded",
                      style: const TextStyle(color: Color(0xFF38BDF8), fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    Text(
                      "${(_receivedBytes / (1024 * 1024)).toStringAsFixed(1)} MB / ${(_totalBytes / (1024 * 1024)).toStringAsFixed(0)} MB",
                      style: const TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade800),
                  onPressed: _cancelDownload,
                  icon: const Icon(Icons.cancel, color: Colors.white),
                  label: const Text("CANCEL DOWNLOAD", style: TextStyle(color: Colors.white)),
                ),
              ] else ...[
                // Action Buttons
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF38BDF8),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: _startDownload,
                  icon: Icon(_isModelReady ? Icons.refresh : Icons.cloud_download, color: Colors.black),
                  label: Text(
                    _isModelReady ? "RE-DOWNLOAD / UPDATE FROM DRIVE" : "DOWNLOAD MODEL FROM DRIVE",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                if (_isModelReady) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: const BorderSide(color: Colors.redAccent),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: _deleteModel,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text("DELETE MODEL WEIGHTS FROM PHONE", style: TextStyle(fontSize: 11)),
                  ),
                ],
              ],

              const SizedBox(height: 12),
              const Divider(color: Colors.white12),
              const SizedBox(height: 6),
              const Text(
                "💡 Note: When model weights are saved on phone, the app operates completely offline without internet or server connection.",
                style: TextStyle(color: Colors.white38, fontSize: 11, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
