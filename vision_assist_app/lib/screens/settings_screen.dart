import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_components.dart';

class SettingsScreen extends StatefulWidget {
  final AppSettings initialSettings;

  const SettingsScreen({super.key, required this.initialSettings});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _backendUrlCtrl;
  late TextEditingController _espUrlCtrl;
  late TextEditingController _hfUrlCtrl;
  late TextEditingController _hfTokenCtrl;
  late TextEditingController _emergencyPhoneCtrl;

  late HfEndpointMode _hfMode;
  late bool _autoDescribe;
  late int _autoInterval;
  late bool _speakAuto;
  late double _speechRate;

  @override
  void initState() {
    super.initState();
    final s = widget.initialSettings;
    _backendUrlCtrl = TextEditingController(text: s.backendUrl);
    _espUrlCtrl = TextEditingController(text: s.esp32WsUrl);
    _hfUrlCtrl = TextEditingController(text: s.hfUrl);
    _hfTokenCtrl = TextEditingController(text: s.hfToken);
    _emergencyPhoneCtrl = TextEditingController(text: s.emergencyPhone);
    _hfMode = s.hfMode;
    _autoDescribe = s.autoDescribe;
    _autoInterval = s.autoDescribeIntervalSec;
    _speakAuto = s.speakAutomatically;
    _speechRate = s.speechRate;
  }

  @override
  void dispose() {
    _backendUrlCtrl.dispose();
    _espUrlCtrl.dispose();
    _hfUrlCtrl.dispose();
    _hfTokenCtrl.dispose();
    _emergencyPhoneCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final updated = widget.initialSettings.copyWith(
      backendUrl: _backendUrlCtrl.text.trim(),
      esp32WsUrl: _espUrlCtrl.text.trim(),
      hfUrl: _hfUrlCtrl.text.trim(),
      hfToken: _hfTokenCtrl.text.trim(),
      hfMode: _hfMode,
      autoDescribe: _autoDescribe,
      autoDescribeIntervalSec: _autoInterval,
      speakAutomatically: _speakAuto,
      speechRate: _speechRate,
      emergencyPhone: _emergencyPhoneCtrl.text.trim(),
    );
    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: _save,
              icon: const Icon(LucideIcons.check, size: 17),
              label: const Text(
                'Save',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          // Connections Section
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  icon: LucideIcons.server,
                  title: 'Connections & Emergency',
                  iconColor: AppColors.userAccent,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _backendUrlCtrl,
                  style: AppTheme.mono(fontSize: 13),
                  decoration: const InputDecoration(
                    labelText: 'Backend Server URL',
                    hintText: 'http://localhost:5000',
                    prefixIcon: Icon(LucideIcons.globe, size: 17),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _espUrlCtrl,
                  style: AppTheme.mono(fontSize: 13),
                  decoration: const InputDecoration(
                    labelText: 'ESP32-CAM WebSocket URL',
                    hintText: 'ws://192.168.4.1:81',
                    prefixIcon: Icon(LucideIcons.wifi, size: 17),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _emergencyPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  style: AppTheme.mono(fontSize: 13),
                  decoration: const InputDecoration(
                    labelText: 'Parent / Emergency Phone (Twilio SMS)',
                    hintText: '+919876543210',
                    prefixIcon: Icon(LucideIcons.phone, size: 17),
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(duration: 260.ms).slideY(begin: 0.04, end: 0),
          const SizedBox(height: 14),

          // Vision AI Section
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  icon: LucideIcons.sparkles,
                  title: 'Moondream1 Vision Model',
                  iconColor: AppColors.parentAccent,
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<HfEndpointMode>(
                  initialValue: _hfMode,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Inference Mode',
                    prefixIcon: Icon(LucideIcons.cpu, size: 17),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: HfEndpointMode.moondreamSpace,
                      child: Text(
                        'Hugging Face Space (vikhyatk/moondream1)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem(
                      value: HfEndpointMode.inferenceApi,
                      child: Text(
                        'Direct Hugging Face Inference API',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem(
                      value: HfEndpointMode.customSpaceJson,
                      child: Text(
                        'Direct Custom Colab / FastAPI URL',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem(
                      value: HfEndpointMode.backendMoondream,
                      child: Text(
                        'Via Node.js Backend',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => _hfMode = val);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _hfUrlCtrl,
                  style: AppTheme.mono(fontSize: 12.5),
                  decoration: const InputDecoration(
                    labelText: 'Model / Space URL',
                    hintText:
                        'https://router.huggingface.co/hf-inference/models/vikhyatk/moondream1',
                    prefixIcon: Icon(LucideIcons.link, size: 17),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _hfTokenCtrl,
                  obscureText: true,
                  style: AppTheme.mono(fontSize: 13),
                  decoration: const InputDecoration(
                    labelText: 'Hugging Face Token (optional)',
                    hintText: 'hf_...',
                    prefixIcon: Icon(LucideIcons.keyRound, size: 17),
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(delay: 70.ms, duration: 280.ms).slideY(begin: 0.04, end: 0),
          const SizedBox(height: 14),

          // Voice & Auto-Describe Section
          SurfaceCard(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  icon: LucideIcons.volume2,
                  title: 'Voice & Auto-Describe',
                  iconColor: AppColors.userAccent,
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Speak Descriptions Automatically',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Read scene descriptions aloud using TTS',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                  value: _speakAuto,
                  onChanged: (v) => setState(() => _speakAuto = v),
                ),
                const Divider(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Speech Rate',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${_speechRate.toStringAsFixed(2)}x',
                            style: AppTheme.mono(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.userAccent,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        min: 0.2,
                        max: 1.0,
                        divisions: 8,
                        value: _speechRate,
                        onChanged: (v) => setState(() => _speechRate = v),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Auto-Describe Periodically',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Continuously analyze new camera frames',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                  value: _autoDescribe,
                  onChanged: (v) => setState(() => _autoDescribe = v),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: _autoDescribe
                      ? Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Describe Interval',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '$_autoInterval sec',
                                    style: AppTheme.mono(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.userAccent,
                                    ),
                                  ),
                                ],
                              ),
                              Slider(
                                min: 2,
                                max: 20,
                                divisions: 18,
                                value: _autoInterval.toDouble(),
                                onChanged: (v) =>
                                    setState(() => _autoInterval = v.round()),
                              ),
                            ],
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ).animate().fadeIn(delay: 140.ms, duration: 280.ms).slideY(begin: 0.04, end: 0),
          const SizedBox(height: 20),

          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(LucideIcons.save, size: 18),
            label: const Text('Save Settings'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.userAccent,
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ).animate().fadeIn(delay: 200.ms, duration: 280.ms),
        ],
      ),
    );
  }
}
