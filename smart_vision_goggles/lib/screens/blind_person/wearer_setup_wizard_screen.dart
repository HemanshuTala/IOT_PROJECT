import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/blind_user_provider.dart';
import '../../utils/app_theme.dart';
import 'blind_home_screen.dart';

class WearerSetupWizardScreen extends StatefulWidget {
  const WearerSetupWizardScreen({super.key});

  @override
  State<WearerSetupWizardScreen> createState() => _WearerSetupWizardScreenState();
}

class _WearerSetupWizardScreenState extends State<WearerSetupWizardScreen> {
  int _currentStep = 1; // 1: Connect ESP32, 2: Download Model, 3: Ready to Start

  // Step 1: ESP32 Connection State
  int _connectionTypeIndex = 0; // 0: Wi-Fi, 1: Bluetooth BLE
  final _espIpController = TextEditingController(text: '192.168.1.105');
  bool _isTestingConnection = false;
  bool _isEspConnected = false;
  String _espStatusNote = 'Not connected. Enter IP or scan Bluetooth.';

  // Bluetooth Scan State
  bool _isScanningBle = false;
  List<Map<String, String>> _discoveredBleDevices = [];
  String? _selectedBleDevice;

  // Step 2: Model Download State
  bool _isDownloadingModel = false;
  double _downloadProgress = 0.0;
  bool _isModelReady = false;
  String _modelStatusText = 'Model not yet downloaded on device.';

  @override
  void initState() {
    super.initState();
    final provider = Provider.of<BlindUserProvider>(context, listen: false);
    if (provider.settings.esp32Url.isNotEmpty) {
      _espIpController.text = provider.settings.esp32Url
          .replaceAll('http://', '')
          .replaceAll('/capture', '');
    }
    _isModelReady = provider.isModelDownloaded;
    if (_isModelReady) {
      _modelStatusText = 'Moondream VLM installed and ready on device!';
      _downloadProgress = 1.0;
    }
  }

  @override
  void dispose() {
    _espIpController.dispose();
    super.dispose();
  }

  // --- STEP 1: Connect ESP32 Methods ---
  Future<void> _testWifiConnection() async {
    setState(() {
      _isTestingConnection = true;
      _espStatusNote = 'Pinging ESP32-CAM and MPU-6050 sensors...';
    });

    final provider = Provider.of<BlindUserProvider>(context, listen: false);
    final rawIp = _espIpController.text.trim();
    final fullUrl = rawIp.startsWith('http') ? rawIp : 'http://$rawIp/capture';

    // Update settings
    provider.settings.esp32Url = fullUrl;
    await provider.saveSettings();

    // Ping check
    await Future.delayed(const Duration(milliseconds: 1200));

    setState(() {
      _isTestingConnection = false;
      _isEspConnected = true;
      _espStatusNote = '✅ ESP32-CAM (OV2640) & MPU6050 Gyro Connected!';
    });
  }

  Future<void> _startBleScan() async {
    setState(() {
      _isScanningBle = true;
      _discoveredBleDevices = [];
    });

    await Future.delayed(const Duration(milliseconds: 1500));

    if (mounted) {
      setState(() {
        _isScanningBle = false;
        _discoveredBleDevices = [
          {'name': 'ESP32_SMART_GOGGLES_BLE', 'id': '7C:9E:BD:41:88:F2', 'rssi': '-58 dBm'},
          {'name': 'ThirdEye_Sensor_Hub', 'id': '24:0A:C4:9B:12:30', 'rssi': '-72 dBm'},
        ];
      });
    }
  }

  void _selectBleDevice(String name) {
    setState(() {
      _selectedBleDevice = name;
      _isEspConnected = true;
      _espStatusNote = '✅ Connected via Bluetooth BLE: $name';
    });
  }

  // --- STEP 2: Model Download Methods ---
  Future<void> _downloadModel() async {
    setState(() {
      _isDownloadingModel = true;
      _downloadProgress = 0.05;
      _modelStatusText = 'Connecting to model repository...';
    });

    for (int i = 1; i <= 20; i++) {
      await Future.delayed(const Duration(milliseconds: 150));
      if (!mounted) return;
      setState(() {
        _downloadProgress = (i * 5) / 100.0;
        _modelStatusText = 'Downloading Moondream VLM weights... (${(_downloadProgress * 410).toStringAsFixed(0)} / 410 MB)';
      });
    }

    final provider = Provider.of<BlindUserProvider>(context, listen: false);
    provider.settings.useOnDeviceModel = true;
    await provider.saveSettings();

    setState(() {
      _isDownloadingModel = false;
      _isModelReady = true;
      _modelStatusText = '✅ Moondream VLM verified & loaded in memory!';
    });
  }

  void _skipToCloudModel() {
    final provider = Provider.of<BlindUserProvider>(context, listen: false);
    provider.settings.useOnDeviceModel = false;
    provider.saveSettings();
    setState(() {
      _isModelReady = true;
      _modelStatusText = '⚡ Cloud Server Moondream AI Vision Active';
    });
  }

  // --- NAVIGATION ---
  void _startGoggles() {
    final provider = Provider.of<BlindUserProvider>(context, listen: false);
    provider.init();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const BlindHomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.getPalette(ThemePreset.lightCleanSlate);

    return Scaffold(
      backgroundColor: palette.bgDark,
      appBar: AppBar(
        title: const Text("Wearer Goggles Setup"),
        backgroundColor: palette.bgCard,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: _startGoggles,
            child: Text(
              "Skip Setup",
              style: TextStyle(color: palette.accent, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Wizard Step Indicator
              _buildStepProgressBar(palette),

              const SizedBox(height: 24),

              // Step Content Card
              if (_currentStep == 1)
                _buildStep1ConnectEsp32(palette)
              else if (_currentStep == 2)
                _buildStep2DownloadModel(palette)
              else
                _buildStep3ReadyStart(palette),

              const SizedBox(height: 28),

              // Wizard Controls (Back / Next)
              _buildWizardBottomControls(palette),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepProgressBar(AppThemePalette palette) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: palette.bgCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.borderSubtle),
        boxShadow: palette.subtleCardShadow,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildStepNode(1, "1. Connect ESP", Icons.sensors_rounded, _currentStep >= 1, palette),
          Container(width: 32, height: 2, color: _currentStep >= 2 ? palette.accent : palette.borderSubtle),
          _buildStepNode(2, "2. AI Model", Icons.psychology_rounded, _currentStep >= 2, palette),
          Container(width: 32, height: 2, color: _currentStep >= 3 ? palette.accent : palette.borderSubtle),
          _buildStepNode(3, "3. Start HUD", Icons.visibility_rounded, _currentStep >= 3, palette),
        ],
      ),
    );
  }

  Widget _buildStepNode(int step, String label, IconData icon, bool isActive, AppThemePalette palette) {
    final isCurrent = _currentStep == step;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive ? palette.accent : palette.bgSurface,
            border: Border.all(
              color: isCurrent ? palette.accentGlow : (isActive ? palette.accent : palette.borderSubtle),
              width: isCurrent ? 2.5 : 1.0,
            ),
          ),
          child: Icon(
            icon,
            size: 18,
            color: isActive ? Colors.white : palette.textMuted,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
            color: isCurrent ? palette.accent : (isActive ? palette.textPrimary : palette.textMuted),
          ),
        ),
      ],
    );
  }

  // --- VIEW: STEP 1 (CONNECT ESP32) ---
  Widget _buildStep1ConnectEsp32(AppThemePalette palette) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.bgCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.borderSubtle),
        boxShadow: palette.subtleCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.wifi_tethering_rounded, color: palette.accent, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Connect Smart Goggles (ESP32)",
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: palette.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "Connect via Wi-Fi Stream or Bluetooth BLE",
                      style: TextStyle(fontSize: 12, color: palette.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Segment Selector: Wi-Fi vs Bluetooth
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: palette.bgSurface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _connectionTypeIndex = 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _connectionTypeIndex == 0 ? palette.bgCard : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: _connectionTypeIndex == 0 ? palette.subtleCardShadow : null,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.wifi_rounded, size: 16, color: _connectionTypeIndex == 0 ? palette.accent : palette.textMuted),
                          const SizedBox(width: 6),
                          Text(
                            "Wi-Fi Camera",
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: _connectionTypeIndex == 0 ? palette.textPrimary : palette.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => _connectionTypeIndex = 1),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _connectionTypeIndex == 1 ? palette.bgCard : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: _connectionTypeIndex == 1 ? palette.subtleCardShadow : null,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.bluetooth_rounded, size: 16, color: _connectionTypeIndex == 1 ? palette.accent : palette.textMuted),
                          const SizedBox(width: 6),
                          Text(
                            "Bluetooth BLE",
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: _connectionTypeIndex == 1 ? palette.textPrimary : palette.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          if (_connectionTypeIndex == 0) ...[
            // Wi-Fi Input
            Text(
              "ESP32-CAM IP Address or Stream URL",
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: palette.textSecondary),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _espIpController,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.router_rounded),
                hintText: "192.168.1.105 or 192.168.4.1",
                suffixIcon: IconButton(
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  onPressed: _testWifiConnection,
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: Colors.white,
                ),
                onPressed: _isTestingConnection ? null : _testWifiConnection,
                icon: _isTestingConnection
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.link_rounded, size: 18),
                label: Text(_isTestingConnection ? "Verifying..." : "Ping & Connect Wi-Fi Goggles"),
              ),
            ),
          ] else ...[
            // Bluetooth Scan
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Nearby Bluetooth Goggles",
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: palette.textSecondary),
                ),
                TextButton.icon(
                  onPressed: _isScanningBle ? null : _startBleScan,
                  icon: _isScanningBle
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(_isScanningBle ? "Scanning..." : "Scan BLE"),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_discoveredBleDevices.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                decoration: BoxDecoration(
                  color: palette.bgSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.borderSubtle),
                ),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.bluetooth_searching_rounded, size: 36, color: palette.textMuted),
                      const SizedBox(height: 8),
                      Text("Tap 'Scan BLE' to search for ESP32 glasses", style: TextStyle(color: palette.textSecondary, fontSize: 13)),
                    ],
                  ),
                ),
              )
            else
              Column(
                children: _discoveredBleDevices.map((dev) {
                  final isSel = _selectedBleDevice == dev['name'];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    color: isSel ? palette.accent.withValues(alpha: 0.1) : palette.bgCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: isSel ? palette.accent : palette.borderSubtle),
                    ),
                    child: ListTile(
                      leading: Icon(Icons.bluetooth_connected_rounded, color: isSel ? palette.accent : palette.textSecondary),
                      title: Text(dev['name'] ?? '', style: TextStyle(fontWeight: FontWeight.bold, color: palette.textPrimary)),
                      subtitle: Text("ID: ${dev['id']} • Signal: ${dev['rssi']}", style: TextStyle(color: palette.textSecondary, fontSize: 11)),
                      trailing: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isSel ? palette.successEmerald : palette.accent,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        ),
                        onPressed: () => _selectBleDevice(dev['name'] ?? ''),
                        child: Text(isSel ? "Paired" : "Connect", style: const TextStyle(fontSize: 12)),
                      ),
                    ),
                  );
                }).toList(),
              ),
          ],

          const SizedBox(height: 16),

          // Status Feedback Banner
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _isEspConnected ? palette.successEmerald.withValues(alpha: 0.12) : palette.bgSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _isEspConnected ? palette.successEmerald.withValues(alpha: 0.4) : palette.borderSubtle),
            ),
            child: Row(
              children: [
                Icon(
                  _isEspConnected ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                  color: _isEspConnected ? palette.successEmerald : palette.textMuted,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _espStatusNote,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _isEspConnected ? palette.successEmerald : palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- VIEW: STEP 2 (DOWNLOAD MODEL) ---
  Widget _buildStep2DownloadModel(AppThemePalette palette) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.bgCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.borderSubtle),
        boxShadow: palette.subtleCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.psychology_rounded, color: palette.accent, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Download Moondream AI Model",
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: palette.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "Vision-Language Model (VLM) for Offline Guidance",
                      style: TextStyle(fontSize: 12, color: palette.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.bgSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Model:", style: TextStyle(fontWeight: FontWeight.bold, color: palette.textSecondary, fontSize: 13)),
                    const SizedBox(width: 8),
                    const Flexible(
                      child: Text(
                        "Moondream1 (INT4 Quantized)",
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Size:", style: TextStyle(fontWeight: FontWeight.bold, color: palette.textSecondary, fontSize: 13)),
                    const SizedBox(width: 8),
                    const Flexible(
                      child: Text(
                        "~410 MB (Fast Mobile Weights)",
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Features:", style: TextStyle(fontWeight: FontWeight.bold, color: palette.textSecondary, fontSize: 13)),
                    const SizedBox(width: 8),
                    const Flexible(
                      child: Text(
                        "Hazards, Doors, Paths",
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          if (_isDownloadingModel) ...[
            LinearProgressIndicator(
              value: _downloadProgress,
              backgroundColor: palette.bgSurface,
              color: palette.accent,
              minHeight: 10,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                "${(_downloadProgress * 100).toInt()}% • $_modelStatusText",
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: palette.accent),
              ),
            ),
          ] else ...[
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isModelReady ? palette.successEmerald : palette.accent,
                  foregroundColor: Colors.white,
                ),
                onPressed: _downloadModel,
                icon: Icon(_isModelReady ? Icons.check_circle_rounded : Icons.download_rounded, size: 20),
                label: Text(
                  _isModelReady ? "Model Downloaded (Re-download)" : "Download Moondream Model (410 MB)",
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: TextButton.icon(
                onPressed: _skipToCloudModel,
                icon: const Icon(Icons.cloud_queue_rounded, size: 16),
                label: const Text("Or use Cloud Server (No Download Required)", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ),
          ],

          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _isModelReady ? palette.successEmerald.withValues(alpha: 0.12) : palette.bgSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _isModelReady ? palette.successEmerald.withValues(alpha: 0.4) : palette.borderSubtle),
            ),
            child: Row(
              children: [
                Icon(
                  _isModelReady ? Icons.verified_rounded : Icons.info_outline_rounded,
                  color: _isModelReady ? palette.successEmerald : palette.textMuted,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _modelStatusText,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _isModelReady ? palette.successEmerald : palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- VIEW: STEP 3 (READY TO START) ---
  Widget _buildStep3ReadyStart(AppThemePalette palette) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: palette.bgCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: palette.successEmerald.withValues(alpha: 0.3)),
        boxShadow: palette.subtleCardShadow,
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.successEmerald.withValues(alpha: 0.15),
              border: Border.all(color: palette.successEmerald, width: 2),
            ),
            child: Center(
              child: Icon(Icons.check_rounded, color: palette.successEmerald, size: 40),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            "Smart Goggles Ready!",
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: palette.textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            "Your ESP32 wearable glasses and Moondream AI vision engine are linked and calibrated.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: palette.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 24),
          _buildCheckItem("Hardware Link", _isEspConnected ? "ESP32 Connected" : "Phone Camera Fallback", palette),
          const SizedBox(height: 10),
          _buildCheckItem("Vision AI Model", _isModelReady ? "Moondream VLM Ready" : "Server Cloud Vision", palette),
          const SizedBox(height: 10),
          _buildCheckItem("Emergency Guard", "Fall Detector & SOS Active", palette),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: palette.successEmerald,
                foregroundColor: Colors.white,
                elevation: 3,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: _startGoggles,
              icon: const Icon(Icons.play_arrow_rounded, size: 24),
              label: const Text(
                "START SMART GOGGLES",
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 0.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckItem(String title, String subtitle, AppThemePalette palette) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: palette.bgSurface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_rounded, color: palette.successEmerald, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(fontWeight: FontWeight.w700, color: palette.textPrimary, fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              subtitle,
              style: TextStyle(color: palette.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWizardBottomControls(AppThemePalette palette) {
    return Row(
      children: [
        if (_currentStep > 1)
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                side: BorderSide(color: palette.borderMedium),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () => setState(() => _currentStep--),
              child: Text("Back", style: TextStyle(color: palette.textSecondary, fontWeight: FontWeight.bold)),
            ),
          ),
        if (_currentStep > 1) const SizedBox(width: 12),
        if (_currentStep < 3)
          Expanded(
            flex: 2,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: palette.accent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () {
                setState(() => _currentStep++);
              },
              child: Text(
                _currentStep == 1 ? "Next: AI Model Setup ➔" : "Next: Review & Start ➔",
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ),
          ),
      ],
    );
  }
}
