import 'package:flutter/material.dart';
import '../../models/app_settings.dart';
import '../../utils/app_theme.dart';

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

  String _getSensitivityLabel(double val) {
    if (val < 2.0) return "High Sensitivity (Triggers easily)";
    if (val <= 2.8) return "Balanced (Recommended for daily use)";
    return "Firm Impact Only (Reduces false alarms)";
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppTheme.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: AppTheme.borderSubtle),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 480),
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
                          color: AppTheme.cyanAccent.withValues(alpha: 0.15),
                        ),
                        child: const Icon(Icons.tune_rounded, color: AppTheme.cyanAccent, size: 20),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        "System & Hardware Setup",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white54, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // SECTION 1: AI VISION PROCESSING ENGINE
              _buildSectionTitle("AI VISION ENGINE"),
              const SizedBox(height: 8),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _useOnDeviceModel
                      ? AppTheme.emeraldAccent.withValues(alpha: 0.1)
                      : const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _useOnDeviceModel
                        ? AppTheme.emeraldAccent.withValues(alpha: 0.5)
                        : AppTheme.borderSubtle,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _useOnDeviceModel ? Icons.memory_rounded : Icons.cloud_outlined,
                              color: _useOnDeviceModel ? AppTheme.emeraldAccent : AppTheme.cyanAccent,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _useOnDeviceModel ? "Embedded On-Device AI" : "Cloud Moondream AI",
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        Switch(
                          value: _useOnDeviceModel,
                          activeThumbColor: AppTheme.emeraldAccent,
                          activeTrackColor: AppTheme.emeraldAccent.withValues(alpha: 0.3),
                          onChanged: (v) => setState(() => _useOnDeviceModel = v),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _useOnDeviceModel
                          ? "✅ Runs 100% on phone CPU/NPU. Low latency, zero server required."
                          : "🌐 Uses high-accuracy Moondream VLM server for detailed descriptions.",
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // SECTION 2: HARDWARE & NETWORK
              _buildSectionTitle("CONNECTIVITY & HARDWARE"),
              const SizedBox(height: 8),

              _buildInputField(
                label: "Express Backend URL (Caretaker Alerts)",
                controller: _backendCtrl,
                hintText: "http://192.168.1.100:5000",
                icon: Icons.dns_rounded,
              ),

              const SizedBox(height: 10),

              _buildInputField(
                label: "ESP32-CAM Goggles Video Stream URL",
                controller: _esp32Ctrl,
                hintText: "http://192.168.1.105/capture",
                icon: Icons.videocam_rounded,
              ),

              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.camera_alt_outlined, color: Colors.white70, size: 18),
                        SizedBox(width: 8),
                        Text(
                          "Use Phone Camera as Fallback",
                          style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    Switch(
                      value: _usePhoneCamera,
                      activeThumbColor: AppTheme.cyanAccent,
                      activeTrackColor: AppTheme.cyanAccent.withValues(alpha: 0.3),
                      onChanged: (v) => setState(() => _usePhoneCamera = v),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // SECTION 3: EMERGENCY CONTACTS & USER PROFILE
              _buildSectionTitle("EMERGENCY PROFILE"),
              const SizedBox(height: 8),

              _buildInputField(
                label: "Blind User Name",
                controller: _userNameCtrl,
                hintText: "e.g. Alex",
                icon: Icons.person_outline_rounded,
              ),

              const SizedBox(height: 10),

              _buildInputField(
                label: "Caretaker / Guardian Phone",
                controller: _caretakerPhoneCtrl,
                hintText: "+1234567890",
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
              ),

              const SizedBox(height: 10),

              _buildInputField(
                label: "Blind User Phone (For Caretaker to Call)",
                controller: _blindPhoneCtrl,
                hintText: "+1234567890",
                icon: Icons.contact_phone_outlined,
                keyboardType: TextInputType.phone,
              ),

              const SizedBox(height: 16),

              // SECTION 4: TWILIO CLOUD ALERTS
              _buildSectionTitle("TWILIO CLOUD SMS & CALL AUTOMATION"),
              const SizedBox(height: 8),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppTheme.emeraldAccent.withValues(alpha: 0.15),
                          ),
                          child: const Icon(Icons.check_circle_rounded, color: AppTheme.emeraldAccent, size: 16),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          "Twilio API Key Attached",
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "• API Key SID: SK9a3b91ce1dc2521a368d20f579125137\n• Auto-dispatches emergency SMS with live GPS Maps\n• Auto-calls parent phone with Text-to-Speech voice",
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 11, height: 1.4),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // SECTION 5: FALL SENSITIVITY
              _buildSectionTitle("FALL SENSOR SENSITIVITY"),
              const SizedBox(height: 8),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Impact Trigger Threshold",
                          style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.amberAccent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            "${_fallThreshold.toStringAsFixed(1)} G",
                            style: const TextStyle(
                              color: AppTheme.amberAccent,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _getSensitivityLabel(_fallThreshold),
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11),
                    ),
                    Slider(
                      value: _fallThreshold,
                      min: 1.5,
                      max: 4.5,
                      divisions: 30,
                      label: "${_fallThreshold.toStringAsFixed(1)}G",
                      activeColor: AppTheme.amberAccent,
                      inactiveColor: Colors.white12,
                      onChanged: (v) => setState(() => _fallThreshold = v),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Actions
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white70,
                        side: BorderSide(color: AppTheme.borderSubtle),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text("CANCEL", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.cyanAccent,
                        foregroundColor: const Color(0xFF0A0E17),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        elevation: 3,
                      ),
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
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.save_rounded, size: 18),
                          SizedBox(width: 6),
                          Text(
                            "SAVE CONFIG",
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  )
                ],
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        color: AppTheme.cyanAccent,
        fontSize: 11,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.0,
      ),
    );
  }

  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          decoration: InputDecoration(
            hintText: hintText,
            prefixIcon: Icon(icon, color: Colors.white38, size: 18),
            fillColor: const Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }
}
