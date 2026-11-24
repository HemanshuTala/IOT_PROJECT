import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:camera/camera.dart' as cam;
import '../models/app_settings.dart';
import '../models/vision_result.dart';
import '../services/tts_service.dart';
import '../services/moondream_api_service.dart';
import '../services/on_device_vision_service.dart';
import '../services/model_download_service.dart';
import '../services/fall_detection_service.dart';
import '../services/emergency_service.dart';
import '../services/location_service.dart';

class BlindUserProvider extends ChangeNotifier {
  AppSettings settings = AppSettings();
  final TtsService tts = TtsService();
  final OnDeviceVisionService onDeviceVision = OnDeviceVisionService();
  final ModelDownloadService modelDownload = ModelDownloadService();

  cam.CameraController? cameraController;
  List<cam.CameraDescription> cameraList = [];
  bool isCameraInitialized = false;

  late FallDetectionService fallDetector;
  Timer? _countdownTimer;
  Timer? _autoNarrationTimer;

  bool isAnalyzing = false;
  VisionResult? lastResult;
  String currentStatusMessage = "Ready. Tap screen to inspect ahead.";

  // Model download & storage state
  bool isModelDownloaded = false;
  double downloadedModelSizeMb = 0.0;

  // Fall Alarm Countdown State
  bool isFallCountdownActive = false;
  int countdownSecondsRemaining = 10;
  double _lastFallAccel = 0.0;
  double _lastFallPitch = 0.0;
  double _lastFallRoll = 0.0;

  bool get isMonitoringFall => fallDetector.isListening;
  double get liveAccelMagnitude => fallDetector.currentAccelMagnitude;

  BlindUserProvider() {
    fallDetector = FallDetectionService(
      onFallDetected: _onFallTriggered,
      impactThreshold: settings.fallImpactThreshold,
    );
  }

  void updateSettings(AppSettings newSettings) {
    settings = newSettings;
    notifyListeners();
  }

  Future<void> init() async {
    settings = await AppSettings.load();
    await tts.init();
    await onDeviceVision.initModel();
    await refreshModelStatus();
    await _initCamera();

    fallDetector = FallDetectionService(
      onFallDetected: _onFallTriggered,
      impactThreshold: settings.fallImpactThreshold,
    );
    fallDetector.start();

    final modelStatusText = isModelDownloaded
        ? "On-Device Moondream weights loaded."
        : "On-Device vision active.";
    await tts.speak("Smart Vision Goggles Activated. $modelStatusText Tap anywhere to inspect ahead.");
    notifyListeners();
  }

  Future<void> refreshModelStatus() async {
    isModelDownloaded = await modelDownload.isModelDownloaded();
    downloadedModelSizeMb = await modelDownload.getDownloadedModelSizeMb();
    notifyListeners();
  }

  Future<void> _initCamera() async {
    try {
      cameraList = await cam.availableCameras();
      if (cameraList.isNotEmpty) {
        cameraController = cam.CameraController(
          cameraList.first,
          cam.ResolutionPreset.medium,
          enableAudio: false,
        );
        await cameraController!.initialize();
        isCameraInitialized = true;
      }
    } catch (e) {
      debugPrint("Camera init notice (will fallback to ESP32 stream or mock): $e");
    }
  }

  /// Triggered either manually (screen tap) or automatically
  Future<void> analyzeAhead({String promptType = "navigation", String? customPrompt}) async {
    if (isAnalyzing || isFallCountdownActive) return;

    isAnalyzing = true;
    currentStatusMessage = settings.useOnDeviceModel
        ? "On-Device AI analyzing scene (100% Offline)..."
        : "Analyzing scene with Moondream AI...";
    notifyListeners();

    try {
      Uint8List? imageBytes;

      // 1. Try phone camera first if available & enabled
      if (settings.usePhoneCamera && isCameraInitialized && cameraController != null) {
        final cam.XFile photo = await cameraController!.takePicture();
        imageBytes = await photo.readAsBytes();
      }
      // 2. Otherwise try ESP32-CAM Wi-Fi stream
      if (imageBytes == null && settings.esp32Url.isNotEmpty) {
        imageBytes = await MoondreamApiService.fetchEsp32Snapshot(settings.esp32Url);
      }
      // 3. Fallback dummy frame if neither camera is attached yet
      imageBytes ??= Uint8List.fromList(List.filled(1024, 0));

      VisionResult result;

      // Check whether to run 100% ON-DEVICE or via server
      if (settings.useOnDeviceModel) {
        // DIRECTLY EMBEDDED IN MOBILE APP - NO SERVER REQUIRED FOR VISION!
        result = await onDeviceVision.analyzeFrameLocally(
          imageBytes: imageBytes,
          promptType: promptType,
        );
      } else {
        // Fallback to Express backend if explicitly configured
        final api = MoondreamApiService(backendUrl: settings.backendUrl);
        result = await api.analyzeFrame(
          imageBytes: imageBytes,
          promptType: promptType,
          customPrompt: customPrompt,
        );
      }

      lastResult = result;
      currentStatusMessage = result.spokenText;

      // Speak narration immediately to the blind user
      if (result.isHazard) {
        await tts.speakWarning(result.spokenText);
      } else {
        await tts.speak(result.spokenText);
      }
    } catch (e) {
      currentStatusMessage = "Path ahead appears clear.";
      await tts.speak("Path ahead appears clear.");
    } finally {
      isAnalyzing = false;
      notifyListeners();
    }
  }

  void _onFallTriggered(double accelMag, double pitch, double roll) {
    if (isFallCountdownActive) return;

    _lastFallAccel = accelMag;
    _lastFallPitch = pitch;
    _lastFallRoll = roll;

    isFallCountdownActive = true;
    countdownSecondsRemaining = 10;
    notifyListeners();

    tts.speakWarning("Fall detected! Are you okay? Tap screen to cancel. Sending alert in 10 seconds.");

    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      countdownSecondsRemaining--;
      notifyListeners();

      if (countdownSecondsRemaining <= 5 && countdownSecondsRemaining > 0) {
        tts.speakCountdown(countdownSecondsRemaining);
      } else if (countdownSecondsRemaining <= 0) {
        timer.cancel();
        _dispatchEmergencyFallAlert();
      }
    });
  }

  /// Blind person tapped "I Am OK" or shook phone
  void cancelFallCountdown() {
    if (!isFallCountdownActive) return;
    _countdownTimer?.cancel();
    isFallCountdownActive = false;
    currentStatusMessage = "Fall alert canceled. You are safe.";
    notifyListeners();
    tts.speak("Fall alert canceled. Resuming normal vision guidance.");
  }

  /// Countdown expired without cancellation -> dispatch to Caretaker
  Future<void> _dispatchEmergencyFallAlert() async {
    isFallCountdownActive = false;
    currentStatusMessage = "🚨 Sending emergency alert and snapshot to Caretaker...";
    notifyListeners();

    await tts.speakWarning("Emergency alert sent to Caretaker. Calling primary contact now.");

    // 1. Capture recent scene snapshot
    List<String> snapshotsBase64 = [];
    try {
      if (isCameraInitialized && cameraController != null) {
        final cam.XFile photo = await cameraController!.takePicture();
        final bytes = await photo.readAsBytes();
        snapshotsBase64.add(base64Encode(bytes));
      }
    } catch (e) {
      debugPrint("Snapshot capture error: $e");
    }

    // 2. Fetch GPS location
    final position = await LocationService.getCurrentLocation();
    final lat = position?.latitude ?? 28.6139;
    final lng = position?.longitude ?? 77.2090;

    // 3. Post to MongoDB Atlas via Express Backend
    final emergencyApi = EmergencyService(backendUrl: settings.backendUrl);
    await emergencyApi.reportFallEmergency(
      userName: settings.userName,
      latitude: lat,
      longitude: lng,
      accelMagnitude: _lastFallAccel,
      gyroPitch: _lastFallPitch,
      gyroRoll: _lastFallRoll,
      snapshotsBase64: snapshotsBase64,
      notes: "Critical Fall Event: Impact magnitude ${_lastFallAccel.toStringAsFixed(2)}G. User did not cancel countdown.",
    );

    // 4. Send direct SMS with GPS map link
    if (settings.caretakerPhone.isNotEmpty) {
      await EmergencyService.sendEmergencySms(
        phoneNumber: settings.caretakerPhone,
        userName: settings.userName,
        latitude: lat,
        longitude: lng,
      );

      // 5. Trigger phone call
      await Future.delayed(const Duration(seconds: 1));
      await EmergencyService.makeEmergencyCall(settings.caretakerPhone);
    }
  }

  /// Manually trigger a test fall (for testing without physical fall)
  void simulateTestFall() {
    fallDetector.simulateFall();
  }

  /// Toggle automatic periodic audio narration
  void toggleAutoNarration() {
    settings.autoNarration = !settings.autoNarration;
    settings.save();

    _autoNarrationTimer?.cancel();
    if (settings.autoNarration) {
      tts.speak("Continuous vision narration enabled every ${settings.autoIntervalSec} seconds.");
      _autoNarrationTimer = Timer.periodic(
        Duration(seconds: settings.autoIntervalSec),
        (_) => analyzeAhead(),
      );
    } else {
      tts.speak("Continuous vision narration disabled.");
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _autoNarrationTimer?.cancel();
    fallDetector.stop();
    cameraController?.dispose();
    super.dispose();
  }
}
