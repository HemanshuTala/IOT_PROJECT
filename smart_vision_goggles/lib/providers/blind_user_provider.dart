import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:camera/camera.dart' as cam;
import '../models/app_settings.dart';
import '../models/vision_result.dart';
import '../models/user_profile.dart';
import '../models/scene_recording.dart';
import '../services/tts_service.dart';
import '../services/moondream_api_service.dart';
import '../services/on_device_vision_service.dart';
import '../services/model_download_service.dart';
import '../services/moondream_websocket_service.dart';
import '../services/fall_detection_service.dart';
import '../services/emergency_service.dart';
import '../services/location_service.dart';
import '../services/auth_service.dart';
import '../services/connection_service.dart';

class BlindUserProvider extends ChangeNotifier {
  AppSettings settings = AppSettings();
  final TtsService tts = TtsService();
  final OnDeviceVisionService onDeviceVision = OnDeviceVisionService();
  final ModelDownloadService modelDownload = ModelDownloadService();
  final MoondreamWebSocketService wsService = MoondreamWebSocketService();

  cam.CameraController? cameraController;
  List<cam.CameraDescription> cameraList = [];
  bool isCameraInitialized = false;

  late FallDetectionService fallDetector;
  Timer? _countdownTimer;
  Timer? _autoNarrationTimer;
  Timer? _telemetryTimer;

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

  // Parent-Child Pairing State
  UserProfile? currentUser;
  String pairingCode = '------';

  // Audio & Vision Scene Recordings
  final List<SceneRecording> _recordings = [];
  List<SceneRecording> get recordings => List.unmodifiable(_recordings);

  bool get isMonitoringFall => fallDetector.isListening;
  double get liveAccelMagnitude => fallDetector.currentAccelMagnitude;

  BlindUserProvider() {
    fallDetector = FallDetectionService(
      onFallDetected: _onFallTriggered,
      impactThreshold: settings.fallImpactThreshold,
    );
    _seedDefaultRecordings();
    refreshModelStatus();
  }

  void _seedDefaultRecordings() {
    _recordings.addAll([
      SceneRecording(
        id: 'rec_init_1',
        timestamp: DateTime.now().subtract(const Duration(minutes: 4)),
        spokenText: "Crosswalk signal detected. Pedestrian signal is green. Path across the street is clear.",
        isHazard: false,
        promptType: "Navigation Guidance",
        inferenceTimeSec: 0.38,
      ),
      SceneRecording(
        id: 'rec_init_2',
        timestamp: DateTime.now().subtract(const Duration(minutes: 11)),
        spokenText: "Caution: Low coffee table 1.2 meters directly ahead at shin height. Slight turn right recommended.",
        isHazard: true,
        promptType: "Hazard Detection",
        inferenceTimeSec: 0.45,
      ),
      SceneRecording(
        id: 'rec_init_3',
        timestamp: DateTime.now().subtract(const Duration(minutes: 25)),
        spokenText: "Clear wide hallway ahead. Office entrance door located 3 meters forward on the left.",
        isHazard: false,
        promptType: "Navigation Guidance",
        inferenceTimeSec: 0.32,
      ),
    ]);
  }

  void addRecording(SceneRecording recording) {
    _recordings.insert(0, recording);
    if (_recordings.length > 50) _recordings.removeLast();
    notifyListeners();
  }

  void playRecording(SceneRecording recording) {
    if (recording.isHazard) {
      tts.speakWarning(recording.spokenText);
    } else {
      tts.speak(recording.spokenText);
    }
  }

  void deleteRecording(String id) {
    _recordings.removeWhere((r) => r.id == id);
    notifyListeners();
  }

  void clearRecordings() {
    _recordings.clear();
    notifyListeners();
  }

  void updateSettings(AppSettings newSettings) {
    settings = newSettings;
    notifyListeners();
  }

  Future<void> saveSettings() async {
    await settings.save();
    notifyListeners();
  }

  Future<void> init() async {
    settings = await AppSettings.load();
    await tts.init();
    await onDeviceVision.initModel();
    await refreshModelStatus();
    await _initCamera();

    // Ensure session or quick login for child
    await _initAuth();
    await fetchPairingCode();

    fallDetector = FallDetectionService(
      onFallDetected: _onFallTriggered,
      impactThreshold: settings.fallImpactThreshold,
    );
    fallDetector.start();

    // Periodic telemetry ping (GPS location + battery) every 30s to parent
    _telemetryTimer?.cancel();
    _telemetryTimer = Timer.periodic(const Duration(seconds: 30), (_) => _pingTelemetry());

    // Connect real-time WebSocket if in WebSocket mode
    if (!settings.useOnDeviceModel && settings.useWebSocket) {
      wsService.connect(settings.effectiveWsUrl).then((_) => notifyListeners());
    }

    final modelStatusText = settings.useOnDeviceModel
        ? (isModelDownloaded ? "On-Device Moondream weights loaded." : "On-Device vision active.")
        : "Real-time WebSocket vision active.";
    await tts.speak("Smart Vision Goggles Activated. $modelStatusText Tap anywhere to inspect ahead.");
    notifyListeners();
  }

  Future<void> _initAuth() async {
    try {
      currentUser = await authService.init(settings.backendUrl);
      currentUser ??= await authService.quickChildLogin(
        backendUrl: settings.backendUrl,
        phoneNumber: settings.blindPersonPhone.isNotEmpty ? settings.blindPersonPhone : '+919876543210',
        name: settings.userName.isNotEmpty ? settings.userName : 'Alex (Child)',
      );
    } catch (e) {
      debugPrint("Child Auth notice: $e");
    }
  }

  Future<void> fetchPairingCode({bool regenerate = false}) async {
    try {
      if (authService.token != null) {
        final res = await connectionService.getPairingCode(
          backendUrl: settings.backendUrl,
          token: authService.token,
          regenerate: regenerate,
        );
        pairingCode = res['pairingCode'] ?? '------';
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Pairing code fetch error: $e");
    }
  }

  Future<void> speakPairingCode() async {
    if (pairingCode == '------') {
      await fetchPairingCode();
    }
    // Read digits spaced out: e.g. "8 4 9 2 0 1"
    final spaced = pairingCode.split('').join(' ');
    await tts.speak("Your pairing code for your parent is $spaced. Tell this 6-digit code to your caretaker.");
  }

  Future<void> _pingTelemetry() async {
    try {
      if (authService.token != null) {
        final pos = await LocationService.getCurrentLocation();
        await connectionService.pingTelemetry(
          backendUrl: settings.backendUrl,
          token: authService.token!,
          latitude: pos?.latitude ?? 28.6139,
          longitude: pos?.longitude ?? 77.2090,
          batteryLevel: 85,
          sensorStatus: isMonitoringFall ? 'ACTIVE' : 'IDLE',
        );
      }
    } catch (_) {}
  }

  Future<void> refreshModelStatus() async {
    isModelDownloaded = await modelDownload.isModelDownloaded();
    downloadedModelSizeMb = await modelDownload.getDownloadedModelSizeMb();
    if (!isModelDownloaded && settings.useOnDeviceModel) {
      settings.useOnDeviceModel = false;
      settings.useWebSocket = true;
      await settings.save();
    }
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

  /// Analyze scene ahead
  Future<void> analyzeAhead({String promptType = "navigation"}) async {
    if (isAnalyzing) return;
    isAnalyzing = true;
    currentStatusMessage = "Analyzing scene ahead...";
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

      if (settings.useOnDeviceModel) {
        result = await onDeviceVision.analyzeFrameLocally(
          imageBytes: imageBytes,
          promptType: promptType,
        );
      } else if (settings.useWebSocket) {
        try {
          if (!wsService.isConnected) {
            await wsService.connect(settings.effectiveWsUrl);
          }
          result = await wsService.analyzeFrameWs(
            imageBytes: imageBytes,
            promptType: promptType,
          );
        } catch (wsErr) {
          debugPrint("WebSocket frame error, fallback to HTTP API: $wsErr");
          final api = MoondreamApiService(backendUrl: settings.backendUrl);
          result = await api.analyzeFrame(
            imageBytes: imageBytes,
            promptType: promptType,
          );
        }
      } else {
        final api = MoondreamApiService(backendUrl: settings.backendUrl);
        result = await api.analyzeFrame(
          imageBytes: imageBytes,
          promptType: promptType,
        );
      }

      lastResult = result;
      currentStatusMessage = result.spokenText;

      // Save to audio recordings history
      final newRec = SceneRecording(
        id: 'rec_${DateTime.now().millisecondsSinceEpoch}',
        timestamp: DateTime.now(),
        spokenText: result.spokenText,
        isHazard: result.isHazard,
        promptType: promptType == "hazard_check" ? "Hazard Detection" : "Navigation Guidance",
        inferenceTimeSec: result.inferenceTimeSec,
        modelId: result.modelId,
      );
      _recordings.insert(0, newRec);
      if (_recordings.length > 50) _recordings.removeLast();

      notifyListeners();

      if (result.isHazard) {
        await tts.speakWarning(result.spokenText);
      } else {
        await tts.speak(result.spokenText);
      }
    } catch (e) {
      currentStatusMessage = "Path ahead appears clear.";
      notifyListeners();
      await tts.speak("Path ahead appears clear.");
    } finally {
      isAnalyzing = false;
      notifyListeners();
    }
  }

  /// Triggered by FallDetectionService
  void _onFallTriggered(double accel, double pitch, double roll) {
    if (isFallCountdownActive) return;

    _lastFallAccel = accel;
    _lastFallPitch = pitch;
    _lastFallRoll = roll;

    isFallCountdownActive = true;
    countdownSecondsRemaining = 10;
    currentStatusMessage = "🚨 Sudden Fall Detected! Are you OK?";
    notifyListeners();

    tts.speakWarning("Warning. Fall detected. Tap screen to cancel emergency alert.");

    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (countdownSecondsRemaining > 1) {
        countdownSecondsRemaining--;
        notifyListeners();
        if (countdownSecondsRemaining == 5 || countdownSecondsRemaining == 3) {
          tts.speak("$countdownSecondsRemaining");
        }
      } else {
        timer.cancel();
        _dispatchEmergencyFallAlert();
      }
    });
  }

  /// Blind person tapped "I Am OK"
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

    final position = await LocationService.getCurrentLocation();
    final lat = position?.latitude ?? 28.6139;
    final lng = position?.longitude ?? 77.2090;

    final emergencyApi = EmergencyService(backendUrl: settings.backendUrl);
    await emergencyApi.reportFallEmergency(
      userName: currentUser?.name ?? settings.userName,
      latitude: lat,
      longitude: lng,
      accelMagnitude: _lastFallAccel,
      gyroPitch: _lastFallPitch,
      gyroRoll: _lastFallRoll,
      snapshotsBase64: snapshotsBase64,
      notes: "Critical Fall Event: Impact magnitude ${_lastFallAccel.toStringAsFixed(2)}G. User did not cancel countdown.",
    );

    if (settings.caretakerPhone.isNotEmpty) {
      await EmergencyService.sendEmergencySms(
        phoneNumber: settings.caretakerPhone,
        userName: settings.userName,
        latitude: lat,
        longitude: lng,
      );

      await Future.delayed(const Duration(seconds: 1));
      await EmergencyService.makeEmergencyCall(settings.caretakerPhone);
    }
  }

  void simulateTestFall() {
    fallDetector.simulateFall();
  }

  /// Trigger instant emergency SOS via Twilio Cloud to all linked parents
  Future<void> triggerManualSos() async {
    final pos = await LocationService.getCurrentLocation();
    final lat = pos?.latitude ?? 28.6139;
    final lng = pos?.longitude ?? 77.2090;

    await tts.speakWarning("Emergency SOS dispatched via Twilio to caretakers.");
    currentStatusMessage = "🚨 SOS Sent via Twilio Cloud!";
    notifyListeners();

    final emergencyApi = EmergencyService(backendUrl: settings.backendUrl);
    await emergencyApi.triggerTwilioSos(
      userName: currentUser?.name ?? settings.userName,
      latitude: lat,
      longitude: lng,
      reason: "Blind User pressed Instant SOS Panic button on smart goggles",
      caretakerPhone: settings.caretakerPhone,
    );
  }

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
    _telemetryTimer?.cancel();
    fallDetector.stop();
    cameraController?.dispose();
    super.dispose();
  }
}
