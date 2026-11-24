import 'package:flutter/material.dart';
import 'package:percent_indicator/linear_percent_indicator.dart';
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
    if (mounted) {
      setState(() {
        _isModelReady = downloaded;
        _modelSizeMb = sizeMb;
        _isChecking = false;
      });
    }
  }

  Future<void> _startDownload() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) {
      setState(() => _statusError = "Please enter a valid model download URL.");
      _tts.speak("Please enter a valid URL to download the model.");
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
        setState(() => _statusError = "Download interrupted. Please check network connection.");
        _tts.speak("Download failed. Please check network connection.");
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
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Delete Model Weights?", style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold)),
        content: const Text(
          "This will free up ~410 MB on your device. You can re-download anytime for offline vision.",
          style: TextStyle(color: Color(0xFF475569)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("CANCEL", style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("DELETE"),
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
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Row (Fully Responsive, Never Overflows)
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFEEF2FF),
                    ),
                    child: const Icon(Icons.bolt_rounded, color: Color(0xFF0284C7), size: 20),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      "AI Vision Mode Manager",
                      style: TextStyle(
                        color: Color(0xFF0F172A),
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                        letterSpacing: -0.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8), size: 22),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // FAST REAL-TIME WEBSOCKET MODE (RECOMMENDED - 0 MB DOWNLOAD)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: !widget.settings.useOnDeviceModel && widget.settings.useWebSocket
                        ? const Color(0xFF38BDF8)
                        : Colors.white12,
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.2),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFF0284C7),
                              ),
                              child: const Icon(Icons.bolt_rounded, color: Colors.white, size: 18),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              "⚡ Real-Time WebSocket Mode",
                              style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900),
                            ),
                          ],
                        ),
                        if (!widget.settings.useOnDeviceModel && widget.settings.useWebSocket)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text("ACTIVE", style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      "• 0 MB download on phone (NO waiting for 3.5 GB!)\n• Instant <300ms spoken navigation guidance\n• Zero battery drain or memory crashes on mobile",
                      style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.4),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: !widget.settings.useOnDeviceModel && widget.settings.useWebSocket
                              ? const Color(0xFF059669)
                              : const Color(0xFF0284C7),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        icon: Icon(
                          !widget.settings.useOnDeviceModel && widget.settings.useWebSocket
                              ? Icons.check_circle_rounded
                              : Icons.bolt_rounded,
                          size: 16,
                        ),
                        label: Text(
                          !widget.settings.useOnDeviceModel && widget.settings.useWebSocket
                              ? "REAL-TIME WEBSOCKET ACTIVE"
                              : "USE REAL-TIME WEBSOCKET (0 MB DOWNLOAD)",
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11),
                        ),
                        onPressed: () async {
                          widget.settings.useOnDeviceModel = false;
                          widget.settings.useWebSocket = true;
                          await widget.settings.save();
                          widget.onModelStatusChanged();
                          _tts.speak("Switched to Real-Time WebSocket Mode. Zero download required.");
                          if (mounted) setState(() {});
                        },
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              const Center(
                child: Text(
                  "— OR OPTIONAL OFFLINE STORAGE DOWNLOAD —",
                  style: TextStyle(color: Color(0xFF94A3B8), fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 0.8),
                ),
              ),

              const SizedBox(height: 12),

              // Current Status Card
              if (_isChecking)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(20.0),
                    child: CircularProgressIndicator(color: Color(0xFF4F46E5), strokeWidth: 3),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _isModelReady ? const Color(0xFFECFDF5) : const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _isModelReady ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                      width: 1.4,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _isModelReady ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                        color: _isModelReady ? const Color(0xFF059669) : const Color(0xFFD97706),
                        size: 26,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isModelReady ? "MODEL INSTALLED (READY)" : "MODEL NOT INSTALLED",
                              style: TextStyle(
                                color: _isModelReady ? const Color(0xFF065F46) : const Color(0xFF92400E),
                                fontWeight: FontWeight.w900,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _isModelReady
                                  ? "Weights: ${(_modelSizeMb).toStringAsFixed(0)} MB • On-device offline AI active"
                                  : "Download Moondream weights (410 MB) for on-device inference.",
                              style: TextStyle(
                                color: _isModelReady ? const Color(0xFF047857) : const Color(0xFFB45309),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 16),

              // Download Source URL Label & Preset Button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Model Source",
                    style: TextStyle(color: Color(0xFF475569), fontSize: 12, fontWeight: FontWeight.bold),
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
                    icon: const Icon(Icons.auto_awesome_rounded, size: 13, color: Color(0xFF4F46E5)),
                    label: const Text(
                      "Reset URL",
                      style: TextStyle(fontSize: 11, color: Color(0xFF4F46E5), fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 6),

              // Clean Light TextField
              TextField(
                controller: _urlCtrl,
                enabled: !_isDownloading,
                style: const TextStyle(color: Color(0xFF0F172A), fontSize: 12, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  hintText: "Hugging Face direct URL or Drive link...",
                  hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 1.8),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),

              if (_statusError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _statusError!,
                  style: const TextStyle(color: Color(0xFFDC2626), fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ],

              const SizedBox(height: 18),

              // Progress Section (when downloading)
              if (_isDownloading) ...[
                LinearPercentIndicator(
                  percent: _downloadPercent.clamp(0.0, 1.0),
                  backgroundColor: const Color(0xFFE2E8F0),
                  progressColor: const Color(0xFF4F46E5),
                  lineHeight: 10.0,
                  barRadius: const Radius.circular(5),
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "${(_downloadPercent * 100).toStringAsFixed(1)}% Downloaded",
                      style: const TextStyle(color: Color(0xFF4F46E5), fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    Text(
                      "${(_receivedBytes / (1024 * 1024)).toStringAsFixed(1)} / ${(_totalBytes > 0 ? (_totalBytes / (1024 * 1024)).toStringAsFixed(0) : '410')} MB",
                      style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 44,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEF4444),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    onPressed: _cancelDownload,
                    icon: const Icon(Icons.cancel_rounded, size: 18, color: Colors.white),
                    label: const Text("CANCEL DOWNLOAD", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ),
              ] else ...[
                // Action Buttons
                if (!_isModelReady)
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4F46E5),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 2,
                      ),
                      onPressed: _startDownload,
                      icon: const Icon(Icons.download_rounded, color: Colors.white, size: 20),
                      label: const Text(
                        "DOWNLOAD MODEL (410 MB)",
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 0.3),
                      ),
                    ),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFDC2626),
                            side: const BorderSide(color: Color(0xFFFCA5A5)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: _deleteModel,
                          icon: const Icon(Icons.delete_outline_rounded, size: 18),
                          label: const Text("DELETE", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text("DONE", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
              ],

              const SizedBox(height: 12),

              const Text(
                "💡 Note: Downloaded weights are stored locally in phone cache, enabling 100% offline vision without internet.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 11, height: 1.3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
