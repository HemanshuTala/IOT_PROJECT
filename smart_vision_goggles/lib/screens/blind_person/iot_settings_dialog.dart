import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../models/app_settings.dart';
import '../../services/emergency_service.dart';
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
  late TextEditingController _twilioAccountSidCtrl;
  late TextEditingController _twilioPhoneCtrl;
  late bool _usePhoneCamera;
  late bool _useOnDeviceModel;
  late double _fallThreshold;
  bool _isTestingTwilio = false;

  @override
  void initState() {
    super.initState();
    _backendCtrl = TextEditingController(text: widget.settings.backendUrl);
    _esp32Ctrl = TextEditingController(text: widget.settings.esp32Url);
    _caretakerPhoneCtrl = TextEditingController(text: widget.settings.caretakerPhone);
    _blindPhoneCtrl = TextEditingController(text: widget.settings.blindPersonPhone);
    _userNameCtrl = TextEditingController(text: widget.settings.userName);
    _twilioAccountSidCtrl = TextEditingController();
    _twilioPhoneCtrl = TextEditingController();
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
    _twilioAccountSidCtrl.dispose();
    _twilioPhoneCtrl.dispose();
    super.dispose();
  }

  String _getSensitivityLabel(double val) {
    if (val < 2.0) return "High Sensitivity (Triggers easily)";
    if (val <= 2.8) return "Balanced (Recommended for daily use)";
    return "Firm Impact Only (Reduces false alarms)";
  }

  @override
  Widget build(BuildContext context) {
    final themeController = Provider.of<ThemeController>(context);
    final palette = themeController.palette;

    return Dialog(
      backgroundColor: palette.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: palette.borderSubtle),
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
                          color: palette.accent.withValues(alpha: 0.15),
                        ),
                        child: FaIcon(FontAwesomeIcons.sliders, color: palette.accent, size: 16),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        "System & Hardware Setup",
                        style: AppTheme.titleStyle(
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

              // SECTION 0: THEME & AESTHETICS SELECTOR
              _buildSectionTitle("VISUAL THEME & AESTHETICS", palette),
              const SizedBox(height: 8),

              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.bgSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: palette.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: ThemePreset.values.map((preset) {
                          final isSelected = themeController.currentPreset == preset;
                          final p = AppTheme.getPalette(preset);
                          return GestureDetector(
                            onTap: () {
                              themeController.setPreset(preset);
                            },
                            child: Container(
                              margin: const EdgeInsets.only(right: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: isSelected ? p.accent.withValues(alpha: 0.2) : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected ? p.accent : Colors.white12,
                                  width: isSelected ? 1.8 : 1.0,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: p.primaryGradient,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    preset.displayName,
                                    style: TextStyle(
                                      color: isSelected ? p.accent : Colors.white70,
                                      fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // SECTION 1: AI VISION PROCESSING ENGINE
              _buildSectionTitle("AI VISION ENGINE", palette),
              const SizedBox(height: 8),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _useOnDeviceModel
                      ? palette.successEmerald.withValues(alpha: 0.1)
                      : palette.bgSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _useOnDeviceModel
                        ? palette.successEmerald.withValues(alpha: 0.5)
                        : palette.borderSubtle,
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
                            FaIcon(
                              _useOnDeviceModel ? FontAwesomeIcons.microchip : FontAwesomeIcons.cloud,
                              color: _useOnDeviceModel ? palette.successEmerald : palette.accent,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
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
                          activeThumbColor: palette.successEmerald,
                          activeTrackColor: palette.successEmerald.withValues(alpha: 0.3),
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
              _buildSectionTitle("CONNECTIVITY & HARDWARE", palette),
              const SizedBox(height: 8),

              _buildInputField(
                palette: palette,
                label: "Express Backend URL (Caretaker Alerts)",
                controller: _backendCtrl,
                hintText: "https://iot-project-cuo6.onrender.com",
                icon: Icons.dns_rounded,
              ),

              const SizedBox(height: 10),

              _buildInputField(
                palette: palette,
                label: "ESP32-CAM Goggles Video Stream URL",
                controller: _esp32Ctrl,
                hintText: "http://192.168.1.105/capture",
                icon: Icons.videocam_rounded,
              ),

              const SizedBox(height: 10),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: palette.bgSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.borderSubtle),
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
                      activeThumbColor: palette.accent,
                      activeTrackColor: palette.accent.withValues(alpha: 0.3),
                      onChanged: (v) => setState(() => _usePhoneCamera = v),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // SECTION 3: EMERGENCY CONTACTS & USER PROFILE
              _buildSectionTitle("EMERGENCY PROFILE", palette),
              const SizedBox(height: 8),

              _buildInputField(
                palette: palette,
                label: "Blind User Name",
                controller: _userNameCtrl,
                hintText: "e.g. Alex",
                icon: Icons.person_outline_rounded,
              ),

              const SizedBox(height: 10),

              _buildInputField(
                palette: palette,
                label: "Caretaker / Guardian Phone",
                controller: _caretakerPhoneCtrl,
                hintText: "+1234567890",
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
              ),

              const SizedBox(height: 10),

              _buildInputField(
                palette: palette,
                label: "Blind User Phone (For Caretaker to Call)",
                controller: _blindPhoneCtrl,
                hintText: "+1234567890",
                icon: Icons.contact_phone_outlined,
                keyboardType: TextInputType.phone,
              ),

              const SizedBox(height: 16),

              // SECTION 4: TWILIO CLOUD ALERTS
              _buildSectionTitle("TWILIO CLOUD SMS & CALL AUTOMATION", palette),
              const SizedBox(height: 8),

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
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: palette.successEmerald.withValues(alpha: 0.15),
                          ),
                          child: Icon(Icons.check_circle_rounded, color: palette.successEmerald, size: 16),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          "Twilio API Key Attached (SK9a...)",
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "• Automated emergency SMS with live GPS Maps\n• Automated Text-To-Speech voice calls to Caretaker",
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 11, height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    _buildInputField(
                      palette: palette,
                      label: "Twilio Account SID (Starts with AC)",
                      controller: _twilioAccountSidCtrl,
                      hintText: "ACxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx",
                      icon: Icons.key_rounded,
                    ),
                    const SizedBox(height: 10),
                    _buildInputField(
                      palette: palette,
                      label: "Twilio Virtual Phone Number",
                      controller: _twilioPhoneCtrl,
                      hintText: "+1234567890",
                      icon: Icons.phone_callback_rounded,
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: palette.accent,
                          side: BorderSide(color: palette.accent),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        onPressed: _isTestingTwilio
                            ? null
                            : () async {
                                final to = _caretakerPhoneCtrl.text.trim();
                                if (to.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text("Please enter Caretaker Phone Number above.")),
                                  );
                                  return;
                                }

                                setState(() => _isTestingTwilio = true);
                                final svc = EmergencyService(backendUrl: _backendCtrl.text.trim());
                                final res = await svc.sendTwilioTestSms(to);
                                if (!mounted) return;
                                setState(() => _isTestingTwilio = false);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: palette.bgCard,
                                      content: Text(
                                        res['sent'] == true
                                            ? "✅ Twilio SMS sent to $to!"
                                            : "Twilio Notice: ${res['messageContent'] ?? res['error'] ?? 'Active in simulation'}",
                                        style: const TextStyle(color: Colors.white),
                                      ),
                                    ),
                                  );
                                }
                              },
                        icon: _isTestingTwilio
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.send_rounded, size: 16),
                        label: const Text(
                          "TEST TWILIO CLOUD SMS",
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // SECTION 5: FALL SENSITIVITY
              _buildSectionTitle("FALL SENSOR SENSITIVITY", palette),
              const SizedBox(height: 8),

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
                        const Text(
                          "Impact Trigger Threshold",
                          style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: palette.accent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            "${_fallThreshold.toStringAsFixed(1)} G",
                            style: AppTheme.monoStyle(
                              color: palette.accent,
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
                      activeColor: palette.accent,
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
                        side: BorderSide(color: palette.borderSubtle),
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
                        backgroundColor: palette.accent,
                        foregroundColor: Colors.black,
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
                        widget.settings.themeName = themeController.currentPreset.id;
                        await widget.settings.save();
                        if (_twilioAccountSidCtrl.text.trim().isNotEmpty || _twilioPhoneCtrl.text.trim().isNotEmpty) {
                          EmergencyService(backendUrl: _backendCtrl.text.trim()).updateTwilioConfig(
                            accountSid: _twilioAccountSidCtrl.text.trim(),
                            twilioPhoneNumber: _twilioPhoneCtrl.text.trim(),
                          );
                        }
                        widget.onSaved(widget.settings);
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.save_rounded, size: 18, color: Colors.black),
                          const SizedBox(width: 6),
                          Text(
                            "SAVE CONFIG",
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                              color: Colors.black,
                            ),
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

  Widget _buildSectionTitle(String title, AppThemePalette palette) {
    return Text(
      title,
      style: AppTheme.monoStyle(
        color: palette.accent,
        fontSize: 11,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.0,
      ),
    );
  }

  Widget _buildInputField({
    required AppThemePalette palette,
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
            fillColor: palette.bgSurface,
          ),
        ),
      ],
    );
  }
}
