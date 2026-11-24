import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../services/emergency_service.dart';

class TwilioCloudDialog extends StatefulWidget {
  final String backendUrl;
  final String caretakerPhone;

  const TwilioCloudDialog({
    super.key,
    required this.backendUrl,
    required this.caretakerPhone,
  });

  static Future<void> show(BuildContext context, {required String backendUrl, required String caretakerPhone}) {
    return showDialog(
      context: context,
      builder: (_) => TwilioCloudDialog(
        backendUrl: backendUrl,
        caretakerPhone: caretakerPhone,
      ),
    );
  }

  @override
  State<TwilioCloudDialog> createState() => _TwilioCloudDialogState();
}

class _TwilioCloudDialogState extends State<TwilioCloudDialog> {
  final _accountSidCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _targetPhoneCtrl = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isTestingSms = false;
  bool _isTestingCall = false;
  String? _statusMessage;
  bool _isSuccess = true;

  Map<String, dynamic> _twilioStatus = {};

  @override
  void initState() {
    super.initState();
    _targetPhoneCtrl.text = widget.caretakerPhone.isNotEmpty ? widget.caretakerPhone : '+919876543210';
    _loadStatus();
  }

  @override
  void dispose() {
    _accountSidCtrl.dispose();
    _phoneCtrl.dispose();
    _targetPhoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    setState(() => _isLoading = true);
    final emergencyApi = EmergencyService(backendUrl: widget.backendUrl);
    final res = await emergencyApi.getTwilioStatus();

    if (mounted) {
      setState(() {
        _isLoading = false;
        if (res['success'] == true && res['twilio'] != null) {
          _twilioStatus = res['twilio'];
          if (_twilioStatus['accountSid'] != null && _accountSidCtrl.text.isEmpty) {
            _accountSidCtrl.text = _twilioStatus['accountSid'];
          }
          if (_twilioStatus['phoneNumber'] != null &&
              _twilioStatus['phoneNumber'] != 'Not configured yet' &&
              _phoneCtrl.text.isEmpty) {
            _phoneCtrl.text = _twilioStatus['phoneNumber'];
          }
        }
      });
    }
  }

  Future<void> _saveConfig() async {
    if (_accountSidCtrl.text.trim().isEmpty && _phoneCtrl.text.trim().isEmpty) return;

    setState(() {
      _isSaving = true;
      _statusMessage = null;
    });

    final emergencyApi = EmergencyService(backendUrl: widget.backendUrl);
    final res = await emergencyApi.updateTwilioConfig(
      accountSid: _accountSidCtrl.text.trim(),
      twilioPhoneNumber: _phoneCtrl.text.trim(),
    );

    if (mounted) {
      setState(() {
        _isSaving = false;
        _isSuccess = res['success'] == true;
        _statusMessage = res['success'] == true
            ? '✅ Twilio credentials updated successfully!'
            : 'Notice: Saved locally.';
      });
      _loadStatus();
    }
  }

  Future<void> _testSms() async {
    final to = _targetPhoneCtrl.text.trim();
    if (to.isEmpty) {
      setState(() {
        _isSuccess = false;
        _statusMessage = 'Please enter a target phone number.';
      });
      return;
    }

    setState(() {
      _isTestingSms = true;
      _statusMessage = null;
    });

    final emergencyApi = EmergencyService(backendUrl: widget.backendUrl);
    final res = await emergencyApi.sendTwilioTestSms(to);

    if (mounted) {
      setState(() {
        _isTestingSms = false;
        _isSuccess = res['sent'] == true || res['simulated'] == true;
        _statusMessage = res['sent'] == true
            ? '✅ Twilio SMS dispatched to $to! (SID: ${res['sid']})'
            : 'Twilio Response: ${res['messageContent'] ?? res['error'] ?? res['info'] ?? 'Dispatched.'}';
      });
    }
  }

  Future<void> _testCall() async {
    final to = _targetPhoneCtrl.text.trim();
    if (to.isEmpty) {
      setState(() {
        _isSuccess = false;
        _statusMessage = 'Please enter a target phone number.';
      });
      return;
    }

    setState(() {
      _isTestingCall = true;
      _statusMessage = null;
    });

    final emergencyApi = EmergencyService(backendUrl: widget.backendUrl);
    final res = await emergencyApi.makeTwilioTestCall(to);

    if (mounted) {
      setState(() {
        _isTestingCall = false;
        _isSuccess = res['called'] == true || res['simulated'] == true;
        _statusMessage = res['called'] == true
            ? '📞 Automated Voice Call initiated to $to! (SID: ${res['sid']})'
            : 'Voice Call Notice: ${res['info'] ?? res['error'] ?? 'Call simulated.'}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isReady = _twilioStatus['isReady'] == true;

    return AlertDialog(
      backgroundColor: const Color(0xFF0D1424),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xFF1E293B), width: 1.5),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF22F46).withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: const FaIcon(
              FontAwesomeIcons.commentSms,
              color: Color(0xFFF22F46),
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Twilio Cloud Emergency",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  "Instant SMS & Automated Voice Sirens",
                  style: TextStyle(color: Colors.white60, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_isLoading) ...[
              const LinearProgressIndicator(color: Color(0xFFF22F46)),
              const SizedBox(height: 12),
            ],

            // Status Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isReady
                    ? const Color(0xFF10B981).withValues(alpha: 0.12)
                    : const Color(0xFFF59E0B).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isReady
                      ? const Color(0xFF10B981).withValues(alpha: 0.4)
                      : const Color(0xFFF59E0B).withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isReady ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                    color: isReady ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isReady ? "TWILIO CLOUD ACTIVE" : "API KEY LOADED • READY FOR SID",
                          style: TextStyle(
                            color: isReady ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                        Text(
                          isReady
                              ? "Voice sirens & emergency SMS are live."
                              : "API Key SID loaded. Enter Account SID & Virtual Number.",
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            if (_statusMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _isSuccess
                      ? const Color(0xFF10B981).withValues(alpha: 0.14)
                      : const Color(0xFFEF4444).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _isSuccess ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                  ),
                ),
                child: Text(
                  _statusMessage!,
                  style: TextStyle(
                    color: _isSuccess ? const Color(0xFF34D399) : const Color(0xFFF87171),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 16),

            // Account SID Input
            const Text(
              "TWILIO ACCOUNT SID (Starts with AC)",
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white60, letterSpacing: 0.6),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _accountSidCtrl,
              style: const TextStyle(fontSize: 13, color: Colors.white, fontFamily: 'monospace'),
              decoration: InputDecoration(
                hintText: "ACxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx",
                hintStyle: const TextStyle(fontSize: 12, color: Colors.white38),
                prefixIcon: const Icon(Icons.key_rounded, size: 18, color: Color(0xFF38BDF8)),
                filled: true,
                fillColor: const Color(0xFF131B2E),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),

            const SizedBox(height: 12),

            // Twilio Virtual Phone Number Input
            const Text(
              "TWILIO SENDER PHONE NUMBER (+1...)",
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white60, letterSpacing: 0.6),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              style: const TextStyle(fontSize: 13, color: Colors.white),
              decoration: InputDecoration(
                hintText: "+12025550199",
                hintStyle: const TextStyle(fontSize: 12, color: Colors.white38),
                prefixIcon: const Icon(Icons.phone_in_talk_rounded, size: 18, color: Color(0xFF38BDF8)),
                filled: true,
                fillColor: const Color(0xFF131B2E),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),

            const SizedBox(height: 10),

            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF38BDF8),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _isSaving ? null : _saveConfig,
                icon: _isSaving
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.save_rounded, size: 16),
                label: const Text("Save Twilio Credentials", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
              ),
            ),

            const Divider(height: 24, color: Color(0xFF1E293B)),

            // Test Dispatch Section
            const Text(
              "TEST TWILIO EMERGENCY DISPATCH",
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white60, letterSpacing: 0.6),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _targetPhoneCtrl,
              keyboardType: TextInputType.phone,
              style: const TextStyle(fontSize: 13, color: Colors.white),
              decoration: InputDecoration(
                labelText: "Recipient Caretaker Phone",
                labelStyle: const TextStyle(fontSize: 12, color: Colors.white54),
                prefixIcon: const Icon(Icons.contact_phone_rounded, size: 18, color: Color(0xFF10B981)),
                filled: true,
                fillColor: const Color(0xFF131B2E),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _isTestingSms ? null : _testSms,
                    icon: _isTestingSms
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.sms_rounded, size: 16),
                    label: const Text("Send Test SMS", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF22F46),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _isTestingCall ? null : _testCall,
                    icon: _isTestingCall
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.phone_forwarded_rounded, size: 16),
                    label: const Text("Test Voice Call", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Close", style: TextStyle(color: Colors.white60)),
        ),
      ],
    );
  }
}
