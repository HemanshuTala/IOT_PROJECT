import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../../utils/app_theme.dart';

class AuthScreen extends StatefulWidget {
  final String backendUrl;
  final String initialRole; // 'caretaker' or 'blind_user'
  final VoidCallback onAuthSuccess;

  const AuthScreen({
    super.key,
    required this.backendUrl,
    this.initialRole = 'caretaker',
    required this.onAuthSuccess,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isRegisterMode = false;
  bool _isLoading = false;
  String? _errorMessage;

  // Controllers
  final _phoneOrEmailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  // Child quick login controller
  final _childNameCtrl = TextEditingController(text: 'Alex (Child)');
  final _childPhoneCtrl = TextEditingController(text: '+919876543210');

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialRole == 'blind_user' ? 1 : 0,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _phoneOrEmailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _childNameCtrl.dispose();
    _childPhoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleCaretakerAuth() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (_isRegisterMode) {
        if (_phoneCtrl.text.trim().isEmpty || _passwordCtrl.text.trim().isEmpty) {
          throw Exception('Phone number and password are required.');
        }
        await authService.register(
          backendUrl: widget.backendUrl,
          name: _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : 'Parent Guardian',
          phoneNumber: _phoneCtrl.text.trim(),
          email: _emailCtrl.text.trim().isNotEmpty ? _emailCtrl.text.trim() : null,
          password: _passwordCtrl.text.trim(),
          role: 'caretaker',
        );
      } else {
        if (_phoneOrEmailCtrl.text.trim().isEmpty || _passwordCtrl.text.trim().isEmpty) {
          throw Exception('Please enter phone or email and password.');
        }
        await authService.login(
          backendUrl: widget.backendUrl,
          identifier: _phoneOrEmailCtrl.text.trim(),
          password: _passwordCtrl.text.trim(),
        );
      }

      if (mounted) {
        widget.onAuthSuccess();
        Navigator.pop(context);
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception:', '').trim();
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleChildQuickLogin() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await authService.quickChildLogin(
        backendUrl: widget.backendUrl,
        name: _childNameCtrl.text.trim(),
        phoneNumber: _childPhoneCtrl.text.trim(),
      );

      if (mounted) {
        widget.onAuthSuccess();
        Navigator.pop(context);
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceAll('Exception:', '').trim();
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Account & Family Pairing",
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppTheme.cyanAccent,
          labelColor: AppTheme.cyanAccent,
          unselectedLabelColor: Colors.white54,
          labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          tabs: const [
            Tab(icon: Icon(Icons.shield_rounded, size: 20), text: "CARETAKER / PARENT"),
            Tab(icon: Icon(Icons.remove_red_eye_rounded, size: 20), text: "BLIND USER / CHILD"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // TAB 1: Caretaker Login / Register
          _buildCaretakerTab(),

          // TAB 2: Blind User Quick Setup
          _buildBlindUserTab(),
        ],
      ),
    );
  }

  Widget _buildCaretakerTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.cyanAccent.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.shield_rounded, color: AppTheme.cyanAccent, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isRegisterMode ? "Create Caretaker Account" : "Parent / Caretaker Login",
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _isRegisterMode
                          ? "Sign up to pair and protect your loved ones"
                          : "Access live fall alerts and map tracking",
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          if (_errorMessage != null)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppTheme.roseAlertBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.roseAlert),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded, color: AppTheme.roseAlert, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),

          if (_isRegisterMode) ...[
            _buildField(label: "Full Name", controller: _nameCtrl, icon: Icons.person_outline_rounded, hint: "e.g. Sarah Miller"),
            const SizedBox(height: 14),
            _buildField(label: "Phone Number", controller: _phoneCtrl, icon: Icons.phone_outlined, hint: "+919123456780", keyboardType: TextInputType.phone),
            const SizedBox(height: 14),
            _buildField(label: "Email Address (Optional)", controller: _emailCtrl, icon: Icons.email_outlined, hint: "sarah@example.com", keyboardType: TextInputType.emailAddress),
            const SizedBox(height: 14),
          ] else ...[
            _buildField(label: "Phone Number or Email", controller: _phoneOrEmailCtrl, icon: Icons.account_circle_outlined, hint: "+919123456780 or email"),
            const SizedBox(height: 14),
          ],

          _buildField(label: "Password", controller: _passwordCtrl, icon: Icons.lock_outline_rounded, hint: "••••••••", isPassword: true),

          const SizedBox(height: 24),

          SizedBox(
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.cyanAccent,
                foregroundColor: const Color(0xFF0A0E17),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 4,
              ),
              onPressed: _isLoading ? null : _handleCaretakerAuth,
              child: _isLoading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2.5),
                    )
                  : Text(
                      _isRegisterMode ? "CREATE ACCOUNT & PAIR" : "SIGN IN AS CARETAKER",
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 0.5),
                    ),
            ),
          ),

          const SizedBox(height: 16),

          // Toggle Register / Login
          Center(
            child: TextButton(
              onPressed: () {
                setState(() {
                  _isRegisterMode = !_isRegisterMode;
                  _errorMessage = null;
                });
              },
              child: Text(
                _isRegisterMode
                    ? "Already have an account? Sign In"
                    : "Don't have an account? Create Caretaker Profile",
                style: const TextStyle(color: AppTheme.cyanAccent, fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
          ),

          const SizedBox(height: 16),
          const Divider(color: Colors.white12),
          const SizedBox(height: 16),

          // Demo 1-tap quick sign-in for testing
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white70,
              side: BorderSide(color: AppTheme.borderSubtle),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: () {
              _phoneOrEmailCtrl.text = '+919123456780';
              _passwordCtrl.text = '123456';
              _isRegisterMode = false;
              _handleCaretakerAuth();
            },
            icon: const Icon(Icons.bolt_rounded, color: AppTheme.amberAccent, size: 18),
            label: const Text("1-TAP DEMO CARETAKER LOGIN", style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildBlindUserTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.amberAccent.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.remove_red_eye_rounded, color: AppTheme.amberAccent, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Blind User / Child Setup",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "Accessible instant setup for goggles wearers",
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.amberAccent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.amberAccent.withValues(alpha: 0.4)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline_rounded, color: AppTheme.amberAccent, size: 24),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "Once you enter Blind Mode, a unique 6-digit pairing code will be displayed and spoken aloud for your parent to connect.",
                    style: TextStyle(color: Colors.white, fontSize: 12, height: 1.4, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          _buildField(
            label: "Blind User / Child Name",
            controller: _childNameCtrl,
            icon: Icons.person_outline_rounded,
            hint: "e.g. Alex",
          ),

          const SizedBox(height: 14),

          _buildField(
            label: "Device Phone Number",
            controller: _childPhoneCtrl,
            icon: Icons.phone_outlined,
            hint: "+919876543210",
            keyboardType: TextInputType.phone,
          ),

          const SizedBox(height: 24),

          SizedBox(
            height: 54,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.amberAccent,
                foregroundColor: const Color(0xFF0A0E17),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 4,
              ),
              onPressed: _isLoading ? null : _handleChildQuickLogin,
              icon: const Icon(Icons.check_circle_rounded, size: 22),
              label: const Text(
                "LAUNCH BLIND MODE & GET CODE",
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, letterSpacing: 0.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required String hint,
    bool isPassword = false,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: isPassword,
          keyboardType: keyboardType,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: Colors.white38, size: 20),
            fillColor: const Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }
}
