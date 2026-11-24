import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
import '../../services/model_download_service.dart';
import '../../services/tts_service.dart';
import '../../models/app_settings.dart';
import '../../utils/app_theme.dart';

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

    _tts.speak("Starting Moondream AI model download.");

    final success = await _downloadService.downloadModel(
      customUrl: url,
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
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("CANCEL", style: TextStyle(color: Colors.white60)),
          ),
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
    final themeController = Provider.of<ThemeController>(context);
    final palette = themeController.palette;

    return Dialog(
      backgroundColor: palette.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: palette.borderSubtle),
      ),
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
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.accent.withValues(alpha: 0.15),
                        ),
                        child: FaIcon(FontAwesomeIcons.download, color: palette.accent, size: 16),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        "AI Vision Model Manager",
                        style: AppTheme.titleStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white54),
                    onPressed: () => Navigator.pop(context),
                  )
                ],
              ),
              const SizedBox(height: 14),

              // Current Status Card
              if (_isChecking)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: CircularProgressIndicator(color: palette.accent),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _isModelReady ? const Color(0xFF064E3B) : const Color(0xFF451A03),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _isModelReady ? palette.successEmerald : palette.accent,
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    children: [
                      FaIcon(
                        _isModelReady ? FontAwesomeIcons.circleCheck : FontAwesomeIcons.triangleExclamation,
                        color: _isModelReady ? palette.successEmerald : palette.accent,
                        size: 26,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isModelReady ? "MODEL INSTALLED ON PHONE" : "MODEL NOT INSTALLED",
                              style: TextStyle(
                                color: _isModelReady ? palette.successEmerald : palette.accent,
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _isModelReady
                                  ? "Weights: ${(_modelSizeMb / 1024).toStringAsFixed(2)} GB • 100% Offline AI Ready"
                                  : "Download weights to phone for low-latency offline AI vision.",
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
                    icon: FaIcon(FontAwesomeIcons.wandMagicSparkles, size: 12, color: palette.accent),
                    label: Text(
                      "Official HF Link",
                      style: TextStyle(fontSize: 11, color: palette.accent, fontWeight: FontWeight.w700),
                    ),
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
                  fillColor: palette.bgSurface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),

              if (_statusError != null) ...[
                const SizedBox(height: 8),
                Text(_statusError!, style: TextStyle(color: palette.alertRed, fontSize: 11)),
              ],

              const SizedBox(height: 16),

              // Download progress section with percent_indicator
              if (_isDownloading) ...[
                LinearPercentIndicator(
                  percent: _downloadPercent.clamp(0.0, 1.0),
                  backgroundColor: palette.bgSurface,
                  progressColor: palette.accent,
                  lineHeight: 12.0,
                  barRadius: const Radius.circular(6),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "${(_downloadPercent * 100).toStringAsFixed(1)}% Downloaded",
                      style: TextStyle(color: palette.accent, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    Text(
                      "${(_receivedBytes / (1024 * 1024)).toStringAsFixed(1)} MB / ${(_totalBytes / (1024 * 1024)).toStringAsFixed(0)} MB",
                      style: const TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: palette.alertRed),
                  onPressed: _cancelDownload,
                  icon: const Icon(Icons.cancel, color: Colors.white),
                  label: const Text("CANCEL DOWNLOAD", style: TextStyle(color: Colors.white)),
                ),
              ] else ...[
                // Action Buttons
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: palette.accent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _startDownload,
                  icon: Icon(_isModelReady ? Icons.refresh : Icons.cloud_download, color: Colors.black),
                  label: Text(
                    _isModelReady ? "RE-DOWNLOAD / UPDATE FROM DRIVE" : "DOWNLOAD MODEL FROM DRIVE",
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black),
                  ),
                ),
                if (_isModelReady) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.alertRed,
                      side: BorderSide(color: palette.alertRed),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
