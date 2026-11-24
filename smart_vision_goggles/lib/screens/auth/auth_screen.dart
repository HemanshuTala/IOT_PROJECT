import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../services/auth_service.dart';
import '../../services/connection_service.dart';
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
  final _pairingCodeCtrl = TextEditingController();

  // Child quick login controller
  final _childNameCtrl = TextEditingController(text: 'Alex (Ward)');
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
    _pairingCodeCtrl.dispose();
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

      // Automatically pair with child code if provided during login/registration
      if (_pairingCodeCtrl.text.trim().isNotEmpty && authService.token != null) {
        try {
          await connectionService.pairWithChild(
            backendUrl: widget.backendUrl,
            token: authService.token!,
            pairingCode: _pairingCodeCtrl.text.trim(),
          );
        } catch (_) {}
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
    final themeController = Provider.of<ThemeController>(context);
    final palette = themeController.palette;

    return Scaffold(
      backgroundColor: palette.bgDark,
      appBar: AppBar(
        backgroundColor: palette.bgDark,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Account & Family Pairing",
          style: AppTheme.titleStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: palette.accent,
          labelColor: palette.accent,
          unselectedLabelColor: Colors.white54,
          labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
          tabs: const [
            Tab(icon: FaIcon(FontAwesomeIcons.shieldHeart, size: 16), text: "CARETAKER / PARENT"),
            Tab(icon: FaIcon(FontAwesomeIcons.eye, size: 16), text: "BLIND USER / WARD"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // TAB 1: Caretaker Login / Register
          _buildCaretakerTab(palette),

          // TAB 2: Blind User Quick Setup
          _buildBlindUserTab(palette),
        ],
      ),
    );
  }

  Widget _buildCaretakerTab(AppThemePalette palette) {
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
                  color: palette.accent.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: FaIcon(FontAwesomeIcons.shieldHalved, color: palette.accent, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isRegisterMode ? "Create Caretaker Account" : "Parent / Caretaker Login",
                      style: AppTheme.titleStyle(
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
                color: palette.alertRedBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.alertRed.withValues(alpha: 0.5)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, color: palette.alertRed, size: 18),
                  const SizedBox(width: 8),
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
            _buildTextField(
              palette: palette,
              label: "Guardian Full Name",
              controller: _nameCtrl,
              icon: Icons.person_rounded,
              hint: "e.g. John Doe",
            ),
            const SizedBox(height: 12),
            _buildTextField(
              palette: palette,
              label: "Guardian Phone Number",
              controller: _phoneCtrl,
              icon: Icons.phone_rounded,
              hint: "+919876543210",
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            _buildTextField(
              palette: palette,
              label: "Email Address (Optional)",
              controller: _emailCtrl,
              icon: Icons.email_rounded,
              hint: "parent@example.com",
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 12),
          ] else ...[
            _buildTextField(
              palette: palette,
              label: "Phone or Email",
              controller: _phoneOrEmailCtrl,
              icon: Icons.account_circle_rounded,
              hint: "+919876543210 or email",
            ),
            const SizedBox(height: 12),
          ],

          _buildTextField(
            palette: palette,
            label: "Password",
            controller: _passwordCtrl,
            icon: Icons.lock_rounded,
            hint: "••••••••",
            obscureText: true,
          ),

          const SizedBox(height: 12),

          // Optional Child Pairing Code for immediate family linking
          _buildTextField(
            palette: palette,
            label: "Child Pairing Code (Optional)",
            controller: _pairingCodeCtrl,
            icon: Icons.qr_code_2_rounded,
            hint: "e.g. 784219 (shown on child's goggles)",
            keyboardType: TextInputType.text,
          ),

          const SizedBox(height: 24),

          SizedBox(
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: palette.accent,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 3,
              ),
              onPressed: _isLoading ? null : _handleCaretakerAuth,
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2.2),
                    )
                  : Text(
                      _isRegisterMode ? "REGISTER & CONTINUE" : "LOG IN TO DASHBOARD",
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.black),
                    ),
            ),
          ),

          const SizedBox(height: 16),

          Center(
            child: TextButton(
              onPressed: () {
                setState(() {
                  _isRegisterMode = !_isRegisterMode;
                  _errorMessage = null;
                });
              },
              child: Text(
                _isRegisterMode ? "Already have an account? Log In" : "Need a new account? Register here",
                style: TextStyle(
                  color: palette.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBlindUserTab(AppThemePalette palette) {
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
                  color: palette.accent.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: FaIcon(FontAwesomeIcons.glasses, color: palette.accent, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Blind User Device Profile",
                      style: AppTheme.titleStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      "Setup local identity for smart guidance & pairing",
                      style: TextStyle(color: Colors.white54, fontSize: 12),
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
                color: palette.alertRedBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.alertRed.withValues(alpha: 0.5)),
              ),
              child: Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),

          _buildTextField(
            palette: palette,
            label: "User Display Name",
            controller: _childNameCtrl,
            icon: Icons.person_rounded,
            hint: "e.g. Alex",
          ),

          const SizedBox(height: 12),

          _buildTextField(
            palette: palette,
            label: "Device Phone Number (For Emergency Call & SMS)",
            controller: _childPhoneCtrl,
            icon: Icons.phone_rounded,
            hint: "+919876543210",
            keyboardType: TextInputType.phone,
          ),

          const SizedBox(height: 24),

          SizedBox(
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: palette.accent,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 3,
              ),
              onPressed: _isLoading ? null : _handleChildQuickLogin,
              child: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2.2),
                    )
                  : const Text(
                      "CONTINUE WITH PROFILE",
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.black),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required AppThemePalette palette,
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required String hint,
    bool obscureText = false,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 11, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: Colors.white38, size: 18),
            fillColor: palette.bgSurface,
          ),
        ),
      ],
    );
  }
}
