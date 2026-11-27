import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'models/app_settings.dart';
import 'models/sensor_data.dart';
import 'screens/auth_screen.dart';
import 'screens/settings_screen.dart';
import 'services/auth_service.dart';
import 'services/huggingface_service.dart';
import 'services/parent_sync_service.dart';
import 'services/tts_service.dart';

void main() {
  runApp(const VisionAssistUserApp());
}

class VisionAssistUserApp extends StatelessWidget {
  const VisionAssistUserApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Vision Assist (User)',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
          brightness: Brightness.light,
          surface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF0F172A),
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.white,
        ),
        inputDecorationTheme: InputDecorationTheme(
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
        ),
      ),
      home: const AppRoot(),
    );
  }
}

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  final _authService = AuthService();
  AppSettings _settings = const AppSettings();
  AuthSession? _session;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    _settings = await AppSettings.load();
    _session = await _authService.loadSavedSession();
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_session == null) {
      return AuthScreen(
        settings: _settings,
        onAuthenticated: (session, updatedSettings) {
          setState(() {
            _session = session;
            _settings = updatedSettings;
          });
        },
      );
    }

    return Esp32CamMonitor(
      session: _session!,
      initialSettings: _settings,
      onLogout: () async {
        await _authService.logout();
        if (mounted) setState(() => _session = null);
      },
    );
  }
}

class Esp32CamMonitor extends StatefulWidget {
  final AuthSession session;
  final AppSettings initialSettings;
  final VoidCallback onLogout;

  const Esp32CamMonitor({
    super.key,
    required this.session,
    required this.initialSettings,
    required this.onLogout,
  });

  @override
  State<Esp32CamMonitor> createState() => _Esp32CamMonitorState();
}

class _Esp32CamMonitorState extends State<Esp32CamMonitor> {
  final HuggingFaceService _hfService = HuggingFaceService();
  final TtsService _ttsService = TtsService();
  final ParentSyncService _parentSync = ParentSyncService();

  late AppSettings _settings;
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;
  Timer? _autoDescribeTimer;
  Timer? _parentSyncTimer;

  bool _isConnected = false;
  bool _isAnalyzing = false;
  String _statusText = 'Connecting to glasses...';
  String _descriptionText =
      'Tap "Describe Scene" or press the glasses button to hear what is ahead.';
  int _packetCount = 0;

  Uint8List? _imageBytes;
  SensorData _sensorData = const SensorData();
  bool _prevBtnPressed = false;
  DateTime _lastImpactAlert = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastButtonDescribe = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings;
    _initAll();
  }

  Future<void> _initAll() async {
    await _ttsService.init(speechRate: _settings.speechRate);
    await _parentSync.connect(
      backendUrl: _settings.backendUrl,
      authToken: widget.session.token,
    );
    _configureTimers();
    await _connect();
  }

  void _configureTimers() {
    _autoDescribeTimer?.cancel();
    if (_settings.autoDescribe) {
      _autoDescribeTimer = Timer.periodic(
        Duration(seconds: _settings.autoDescribeIntervalSec),
        (_) => _describeCurrentFrame(speakIfError: false),
      );
    }

    _parentSyncTimer?.cancel();
    _parentSyncTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _broadcastStateToParent(includeImage: true),
    );
  }

  Future<void> _connect() async {
    _disconnect();
    setState(() {
      _isConnected = false;
      _statusText = 'Connecting to ${_settings.esp32WsUrl}...';
    });

    try {
      final channel = WebSocketChannel.connect(Uri.parse(_settings.esp32WsUrl));
      await channel.ready;

      _channel = channel;
      setState(() {
        _isConnected = true;
        _statusText = 'Glasses Connected (${_settings.esp32WsUrl})';
      });
      if (_settings.speakAutomatically) {
        _ttsService.speak('Glasses connected.');
      }

      _subscription = _channel!.stream.listen(
        (message) {
          if (message is String) {
            final decoded = jsonDecode(message) as Map<String, dynamic>;
            _handleSensorUpdate(SensorData.fromJson(decoded));
          } else if (message is Uint8List) {
            setState(() {
              _imageBytes = message;
              _packetCount++;
            });
          } else if (message is List<int>) {
            setState(() {
              _imageBytes = Uint8List.fromList(message);
              _packetCount++;
            });
          }
        },
        onError: (error) {
          setState(() {
            _isConnected = false;
            _statusText = 'Stream error: $error';
          });
        },
        onDone: () {
          setState(() {
            _isConnected = false;
            _statusText = 'Disconnected — Tap refresh to reconnect';
          });
        },
      );
    } catch (e) {
      setState(() {
        _isConnected = false;
        _statusText = 'Connection failed: $e';
      });
    }
  }

  void _handleSensorUpdate(SensorData parsed) {
    final now = DateTime.now();
    final risingEdge = parsed.btn && !_prevBtnPressed;
    _prevBtnPressed = parsed.btn;

    setState(() {
      _sensorData = parsed;
      _packetCount++;
    });

    if (risingEdge &&
        now.difference(_lastButtonDescribe) > const Duration(seconds: 2)) {
      _lastButtonDescribe = now;
      _describeCurrentFrame(speakIfError: true);
    }

    if (parsed.isPossibleImpact &&
        now.difference(_lastImpactAlert) > const Duration(seconds: 10)) {
      _lastImpactAlert = now;
      const alertMsg = 'Possible fall or sudden impact detected!';
      if (_settings.speakAutomatically) {
        _ttsService.speak('Alert! Sudden impact detected.');
      }
      _broadcastStateToParent(includeImage: true, alertMessage: alertMsg);
    }
  }

  Future<void> _describeCurrentFrame({bool speakIfError = true}) async {
    if (_isAnalyzing) return;
    final bytes = _imageBytes;
    if (bytes == null || bytes.isEmpty) {
      const msg = 'No camera image received yet from glasses.';
      setState(() => _descriptionText = msg);
      if (speakIfError && _settings.speakAutomatically) {
        await _ttsService.speak(msg);
      }
      return;
    }

    setState(() => _isAnalyzing = true);

    final result = await _hfService.analyzeImage(
      imageBytes: bytes,
      settings: _settings,
      authToken: widget.session.token,
    );

    if (!mounted) return;
    setState(() {
      _isAnalyzing = false;
      _descriptionText = result.text;
    });

    if ((result.success || speakIfError) && _settings.speakAutomatically) {
      await _ttsService.speak(result.text);
    }

    _broadcastStateToParent(includeImage: true);
  }

  void _broadcastStateToParent({
    bool includeImage = false,
    String? alertMessage,
  }) {
    _parentSync.sendUpdate(
      sensor: _sensorData,
      caption: _descriptionText,
      imageBytes: includeImage ? _imageBytes : null,
      alertMessage: alertMessage,
    );
  }

  void _sendManualSos() {
    const msg = 'SOS: User pressed Help / SOS alert!';
    _broadcastStateToParent(includeImage: true, alertMessage: msg);
    _ttsService.speak('SOS alert sent to parent.');
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('SOS alert sent to Parent App')),
    );
  }

  Future<void> _openSettings() async {
    final updated = await Navigator.of(context).push<AppSettings>(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(initialSettings: _settings),
      ),
    );

    if (updated != null) {
      final espChanged = updated.esp32WsUrl != _settings.esp32WsUrl;
      final backendChanged = updated.backendUrl != _settings.backendUrl;
      _settings = updated;
      await _settings.save();
      await _ttsService.setSpeechRate(_settings.speechRate);
      _configureTimers();

      if (backendChanged) {
        await _parentSync.connect(
          backendUrl: _settings.backendUrl,
          authToken: widget.session.token,
        );
      }
      if (espChanged) {
        await _connect();
      } else if (mounted) {
        setState(() {});
      }
    }
  }

  void _disconnect() {
    _subscription?.cancel();
    _channel?.sink.close();
  }

  @override
  void dispose() {
    _autoDescribeTimer?.cancel();
    _parentSyncTimer?.cancel();
    _disconnect();
    _hfService.dispose();
    _parentSync.dispose();
    _ttsService.stop();
    super.dispose();
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool btnPressed = _sensorData.btn;
    final pairingCode = widget.session.user.pairingCode ?? '------';

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          'Vision Assist ($_packetCount pkts)',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _connect,
            tooltip: 'Reconnect Glasses',
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
            tooltip: 'Settings',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: widget.onLogout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Pairing Code + Connection Pill
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              decoration: BoxDecoration(
                color: _isConnected
                    ? const Color(0xFFECFDF5)
                    : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _isConnected
                      ? const Color(0xFFA7F3D0)
                      : const Color(0xFFFECACA),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _isConnected ? Icons.wifi : Icons.wifi_off,
                    size: 18,
                    color: _isConnected
                        ? const Color(0xFF047857)
                        : const Color(0xFFB91C1C),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _statusText,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _isConnected
                            ? const Color(0xFF065F46)
                            : const Color(0xFF991B1B),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: pairingCode));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Pairing code $pairingCode copied'),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: Text(
                        'CODE: $pairingCode',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Live Camera Feed
            Expanded(
              flex: 4,
              child: GestureDetector(
                onTap: () => _describeCurrentFrame(speakIfError: true),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _imageBytes != null
                          ? Image.memory(
                              _imageBytes!,
                              fit: BoxFit.contain,
                              gaplessPlayback: true,
                            )
                          : const Center(
                              child: Text(
                                'Waiting for glasses camera...',
                                style: TextStyle(color: Color(0xFF64748B)),
                              ),
                            ),
                      if (_isAnalyzing)
                        Container(
                          color: Colors.white.withValues(alpha: 0.8),
                          child: const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(),
                                SizedBox(height: 10),
                                Text(
                                  'Analyzing with Moondream1...',
                                  style: TextStyle(
                                    color: Color(0xFF0F172A),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Moondream1 Description Card
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Moondream1 Scene Description',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _ttsService.speak(_descriptionText),
                        icon: const Icon(
                          Icons.volume_up,
                          color: Color(0xFF2563EB),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    _descriptionText,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _isAnalyzing
                        ? null
                        : () => _describeCurrentFrame(speakIfError: true),
                    icon: const Icon(Icons.visibility, size: 22),
                    label: const Text(
                      'DESCRIBE SCENE',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _sendManualSos,
                    icon: const Icon(Icons.sos),
                    label: const Text(
                      'SOS',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Sensor Summary Card
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'MPU6050 & Button (GPIO 13)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: btnPressed
                              ? const Color(0xFF2563EB)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFCBD5E1)),
                        ),
                        child: Text(
                          btnPressed ? 'PRESSED' : 'RELEASED',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: btnPressed
                                ? Colors.white
                                : const Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Accel: X:${_sensorData.ax}  Y:${_sensorData.ay}  Z:${_sensorData.az}  (|a|=${_sensorData.accelMagnitude.toStringAsFixed(1)})',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF475569),
                    ),
                  ),
                  Text(
                    'Gyro:  X:${_sensorData.gx}  Y:${_sensorData.gy}  Z:${_sensorData.gz}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF475569),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
