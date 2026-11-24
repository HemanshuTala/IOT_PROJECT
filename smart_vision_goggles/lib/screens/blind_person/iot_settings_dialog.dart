import 'package:flutter/material.dart';
import '../../models/app_settings.dart';

class IotSettingsDialog extends StatefulWidget {
  final AppSettings settings;
  final Function(AppSettings) onSaved;

  const IotSettingsDialog({
    super.key,
    required this.settings,
    required this.onSaved,
  });

  @override
  State<IotSettingsDialog> createState() => _IotSettingsDialogState();
}

class _IotSettingsDialogState extends State<IotSettingsDialog> {
  late TextEditingController _backendCtrl;
  late TextEditingController _esp32Ctrl;
  late TextEditingController _caretakerPhoneCtrl;
  late TextEditingController _blindPhoneCtrl;
  late TextEditingController _userNameCtrl;
  late bool _usePhoneCamera;
  late bool _useOnDeviceModel;
  late double _fallThreshold;

  @override
  void initState() {
    super.initState();
    _backendCtrl = TextEditingController(text: widget.settings.backendUrl);
    _esp32Ctrl = TextEditingController(text: widget.settings.esp32Url);
    _caretakerPhoneCtrl = TextEditingController(text: widget.settings.caretakerPhone);
    _blindPhoneCtrl = TextEditingController(text: widget.settings.blindPersonPhone);
    _userNameCtrl = TextEditingController(text: widget.settings.userName);
    _usePhoneCamera = widget.settings.usePhoneCamera;
    _useOnDeviceModel = widget.settings.useOnDeviceModel;
    _fallThreshold = widget.settings.fallImpactThreshold;
  }

  @override
  void dispose() {
    _backendCtrl.dispose();
    _esp32Ctrl.dispose();
    _caretakerPhoneCtrl.dispose();
    _blindPhoneCtrl.dispose();
    _userNameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1E293B),
      title: const Row(
        children: [
          Icon(Icons.settings_input_antenna, color: Color(0xFF38BDF8)),
          SizedBox(width: 8),
          Text("AI & IoT Settings", style: TextStyle(color: Colors.white, fontSize: 18)),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ON-DEVICE EMBEDDED MODEL TOGGLE
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _useOnDeviceModel ? const Color(0xFF064E3B) : const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _useOnDeviceModel ? Colors.greenAccent : Colors.white24,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          "📱 EMBEDDED ON-DEVICE AI",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Switch(
                        value: _useOnDeviceModel,
                        activeThumbColor: Colors.greenAccent,
                        activeTrackColor: Colors.green.shade900,
                        onChanged: (v) => setState(() => _useOnDeviceModel = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _useOnDeviceModel
                        ? "✅ Vision model runs 100% on phone CPU/NPU. Zero server needed for vision!"
                        : "🌐 Vision calls Express / Moondream server.",
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            const Text("Express Backend URL (Caretaker Alerts & MongoDB)",
                style: TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 4),
            TextField(
              controller: _backendCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFF0F172A),
                hintText: "http://192.168.1.100:5000",
                hintStyle: const TextStyle(color: Colors.white30),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(height: 12),

            const Text("ESP32-CAM Goggles URL", style: TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 4),
            TextField(
              controller: _esp32Ctrl,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFF0F172A),
                hintText: "http://192.168.1.105/capture",
                hintStyle: const TextStyle(color: Colors.white30),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(height: 12),

            const Text("Caretaker / Parent Phone Number", style: TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 4),
            TextField(
              controller: _caretakerPhoneCtrl,
              keyboardType: TextInputType.phone,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFF0F172A),
                hintText: "+919876543210",
                hintStyle: const TextStyle(color: Colors.white30),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(height: 12),

            const Text("Blind Person Name", style: TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 4),
            TextField(
              controller: _userNameCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFF0F172A),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Use Phone Camera", style: TextStyle(color: Colors.white)),
                Switch(
                  value: _usePhoneCamera,
                  activeThumbColor: const Color(0xFF38BDF8),
                  onChanged: (v) => setState(() => _usePhoneCamera = v),
                ),
              ],
            ),
            const SizedBox(height: 8),

            Text("Fall Impact Sensitivity: ${_fallThreshold.toStringAsFixed(1)}G",
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
            Slider(
              value: _fallThreshold,
              min: 1.5,
              max: 4.5,
              divisions: 30,
              label: "${_fallThreshold.toStringAsFixed(1)}G",
              activeColor: const Color(0xFFF59E0B),
              onChanged: (v) => setState(() => _fallThreshold = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("CANCEL", style: TextStyle(color: Colors.white60)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF38BDF8)),
          onPressed: () async {
            widget.settings.backendUrl = _backendCtrl.text.trim();
            widget.settings.esp32Url = _esp32Ctrl.text.trim();
            widget.settings.caretakerPhone = _caretakerPhoneCtrl.text.trim();
            widget.settings.blindPersonPhone = _blindPhoneCtrl.text.trim();
            widget.settings.userName = _userNameCtrl.text.trim();
            widget.settings.usePhoneCamera = _usePhoneCamera;
            widget.settings.useOnDeviceModel = _useOnDeviceModel;
            widget.settings.fallImpactThreshold = _fallThreshold;
            await widget.settings.save();
            widget.onSaved(widget.settings);
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text("SAVE SETTINGS", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        )
      ],
    );
  }
}
