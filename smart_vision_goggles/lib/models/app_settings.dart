import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  String backendUrl;
  String esp32Url;
  String caretakerPhone;
  String blindPersonPhone;
  String userName;
  String caretakerName;
  bool autoNarration;
  int autoIntervalSec;
  double fallImpactThreshold; // in G (e.g. 2.8G)
  bool usePhoneCamera;
  bool useOnDeviceModel; // Runs AI vision locally on mobile device (3.5 GB download required)
  bool useWebSocket; // Real-time ultra-fast WebSocket streaming (0 MB download on phone)
  String webSocketUrl; // e.g. ws://10.206.1.113:8000/ws/vision
  String googleDriveModelUrl; // Google Drive or direct link to model weights
  String themeName; // 'tactical_amber', 'neon_cyan', 'emerald_shield', 'amethyst_violet'

  AppSettings({
    this.backendUrl = 'https://iot-project-cuo6.onrender.com',
    this.esp32Url = 'http://192.168.1.105:80/capture',
    this.caretakerPhone = '+919876543210',
    this.blindPersonPhone = '+919123456780',
    this.userName = 'Blind User',
    this.caretakerName = 'Caretaker',
    this.autoNarration = false,
    this.autoIntervalSec = 5,
    this.fallImpactThreshold = 2.8,
    this.usePhoneCamera = true,
    this.useOnDeviceModel = false, // Default to false: use fast WebSocket/API so phone needs 0 MB download
    this.useWebSocket = true,
    this.webSocketUrl = 'ws://10.206.1.113:8000/ws/vision',
    this.googleDriveModelUrl = 'https://huggingface.co/vikhyatk/moondream1/resolve/main/model.safetensors',
    this.themeName = 'tactical_amber',
  });

  String get effectiveWsUrl {
    if (webSocketUrl.isNotEmpty) return webSocketUrl;
    // Derive from backendUrl
    final uri = Uri.tryParse(backendUrl);
    if (uri != null) {
      final scheme = uri.scheme == 'https' ? 'wss' : 'ws';
      final portPart = (uri.hasPort && uri.port != 80 && uri.port != 443) ? ':${uri.port}' : '';
      return '$scheme://${uri.host}$portPart/ws/vision';
    }
    return 'ws://10.206.1.113:8000/ws/vision';
  }

  static Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppSettings(
      backendUrl: prefs.getString('backend_url') ?? 'https://iot-project-cuo6.onrender.com',
      esp32Url: prefs.getString('esp32_url') ?? 'http://192.168.1.105:80/capture',
      caretakerPhone: prefs.getString('caretaker_phone') ?? '+919876543210',
      blindPersonPhone: prefs.getString('blind_person_phone') ?? '+919123456780',
      userName: prefs.getString('user_name') ?? 'Blind User',
      caretakerName: prefs.getString('caretaker_name') ?? 'Caretaker',
      autoNarration: prefs.getBool('auto_narration') ?? false,
      autoIntervalSec: prefs.getInt('auto_interval_sec') ?? 5,
      fallImpactThreshold: prefs.getDouble('fall_threshold') ?? 2.8,
      usePhoneCamera: prefs.getBool('use_phone_camera') ?? true,
      useOnDeviceModel: prefs.getBool('use_on_device_model') ?? false,
      useWebSocket: prefs.getBool('use_websocket') ?? true,
      webSocketUrl: prefs.getString('websocket_url') ?? 'ws://10.206.1.113:8000/ws/vision',
      googleDriveModelUrl: prefs.getString('google_drive_model_url') ?? 'https://huggingface.co/vikhyatk/moondream1/resolve/main/model.safetensors',
      themeName: prefs.getString('theme_name') ?? 'tactical_amber',
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('backend_url', backendUrl);
    await prefs.setString('esp32_url', esp32Url);
    await prefs.setString('caretaker_phone', caretakerPhone);
    await prefs.setString('blind_person_phone', blindPersonPhone);
    await prefs.setString('user_name', userName);
    await prefs.setString('caretaker_name', caretakerName);
    await prefs.setBool('auto_narration', autoNarration);
    await prefs.setInt('auto_interval_sec', autoIntervalSec);
    await prefs.setDouble('fall_threshold', fallImpactThreshold);
    await prefs.setBool('use_phone_camera', usePhoneCamera);
    await prefs.setBool('use_on_device_model', useOnDeviceModel);
    await prefs.setBool('use_websocket', useWebSocket);
    await prefs.setString('websocket_url', webSocketUrl);
    await prefs.setString('google_drive_model_url', googleDriveModelUrl);
    await prefs.setString('theme_name', themeName);
  }
}
