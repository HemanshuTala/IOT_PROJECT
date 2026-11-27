import 'package:flutter/material.dart';
import '../models/app_settings.dart';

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
    );
    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('SAVE', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Connections',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _backendUrlCtrl,
            decoration: const InputDecoration(
              labelText: 'Backend Server URL',
              hintText: 'http://192.168.1.10:5000',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _espUrlCtrl,
            decoration: const InputDecoration(
              labelText: 'ESP32-CAM WebSocket URL',
              hintText: 'ws://192.168.4.1:81',
            ),
          ),
          const Divider(height: 32),
          const Text(
            'Moondream1 Vision Model (Hugging Face)',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<HfEndpointMode>(
            initialValue: _hfMode,
            decoration: const InputDecoration(labelText: 'Inference Mode'),
            items: const [
              DropdownMenuItem(
                value: HfEndpointMode.backendMoondream,
                child: Text('Via Backend (vikhyatk/moondream1)'),
              ),
              DropdownMenuItem(
                value: HfEndpointMode.inferenceApi,
                child: Text('Direct Hugging Face Inference API'),
              ),
              DropdownMenuItem(
                value: HfEndpointMode.customSpaceJson,
                child: Text('Direct Custom HF Space / Colab URL'),
              ),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _hfMode = val);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _hfUrlCtrl,
            decoration: const InputDecoration(
              labelText: 'Model / Space URL',
              hintText:
                  'https://router.huggingface.co/hf-inference/models/vikhyatk/moondream1',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _hfTokenCtrl,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Hugging Face Token (optional)',
              hintText: 'hf_...',
            ),
          ),
          const Divider(height: 32),
          const Text(
            'Voice & Auto-Describe',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          SwitchListTile(
            title: const Text('Speak Descriptions Automatically (TTS)'),
            value: _speakAuto,
            onChanged: (v) => setState(() => _speakAuto = v),
          ),
          ListTile(
            title: Text('Speech Rate: ${_speechRate.toStringAsFixed(2)}'),
            subtitle: Slider(
              min: 0.2,
              max: 1.0,
              divisions: 8,
              value: _speechRate,
              onChanged: (v) => setState(() => _speechRate = v),
            ),
          ),
          SwitchListTile(
            title: const Text('Auto-Describe Periodically'),
            value: _autoDescribe,
            onChanged: (v) => setState(() => _autoDescribe = v),
          ),
          if (_autoDescribe)
            ListTile(
              title: Text('Interval: every $_autoInterval seconds'),
              subtitle: Slider(
                min: 2,
                max: 20,
                divisions: 18,
                value: _autoInterval.toDouble(),
                onChanged: (v) => setState(() => _autoInterval = v.round()),
              ),
            ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _save,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text('Save Settings'),
          ),
        ],
      ),
    );
  }
}
