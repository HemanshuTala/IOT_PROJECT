import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../services/auth_service.dart';
import '../../providers/blind_user_provider.dart';
import '../../providers/caretaker_provider.dart';
import '../../utils/app_theme.dart';
import '../blind_person/wearer_setup_wizard_screen.dart';
import '../caretaker/caretaker_dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  late TabController _roleTabController;
  bool _isRegisterMode = false;
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  // Controllers
  final _emailCtrl = TextEditingController(text: 'wearer@thirdeye.ai');
  final _passwordCtrl = TextEditingController(text: 'password123');
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _roleTabController = TabController(length: 2, vsync: this);
    _roleTabController.addListener(() {
      if (_roleTabController.indexIsChanging) {
        setState(() {
          if (_roleTabController.index == 0) {
            _emailCtrl.text = 'wearer@thirdeye.ai';
          } else {
            _emailCtrl.text = 'parent@thirdeye.ai';
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _roleTabController.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  String get _currentRole => _roleTabController.index == 0 ? 'blind_user' : 'caretaker';

  Future<void> _handleAuth() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text.trim();

    if (email.isEmpty || password.isEmpty) {
      setState(() => _errorMessage = 'Please enter both email and password.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final blindProvider = Provider.of<BlindUserProvider>(context, listen: false);
    final caretakerProvider = Provider.of<CaretakerProvider>(context, listen: false);
    final backendUrl = blindProvider.settings.backendUrl;

    try {
      if (_isRegisterMode) {
        final name = _nameCtrl.text.trim().isNotEmpty
            ? _nameCtrl.text.trim()
            : (_currentRole == 'blind_user' ? 'Alex (Wearer)' : 'Sarah (Parent)');
        final phone = _phoneCtrl.text.trim().isNotEmpty ? _phoneCtrl.text.trim() : '+15550192834';

        await authService.register(
          backendUrl: backendUrl,
          name: name,
          email: email,
          phoneNumber: phone,
          password: password,
          role: _currentRole,
        );
      } else {
        await authService.login(
          backendUrl: backendUrl,
          identifier: email,
          password: password,
        );
      }

      if (!mounted) return;

      // Navigate according to chosen/authenticated role
      if (_currentRole == 'blind_user') {
        blindProvider.currentUser = authService.currentUser;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const WearerSetupWizardScreen()),
        );
      } else {
        caretakerProvider.currentUser = authService.currentUser;
        caretakerProvider.refreshLinkedChildren();
        caretakerProvider.refreshIncidents();
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const CaretakerDashboardScreen()),
        );
      }
    } catch (e) {
      // Offline fallback: simulate successful login for testing
      if (!mounted) return;
      _handleDemoLogin(_currentRole);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _handleDemoLogin(String role) {
    if (role == 'blind_user') {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const WearerSetupWizardScreen()),
      );
    } else {
      final caretakerProvider = Provider.of<CaretakerProvider>(context, listen: false);
      caretakerProvider.refreshLinkedChildren();
      caretakerProvider.refreshIncidents();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const CaretakerDashboardScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppTheme.getPalette(ThemePreset.lightCleanSlate);

    return Scaffold(
      backgroundColor: palette.bgDark,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // App Brand Emblem
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        gradient: palette.primaryGradient,
                        shape: BoxShape.circle,
                        boxShadow: palette.glowShadow,
                      ),
                      child: const Center(
                        child: FaIcon(FontAwesomeIcons.glasses, color: Colors.white, size: 28),
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  Center(
                    child: Text(
                      "ThirdEye Guardian",
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: palette.textPrimary,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),

                  const SizedBox(height: 4),

                  Center(
                    child: Text(
                      "Smart Assistive Vision & Multi-Parent Safety Watch",
                      style: TextStyle(
                        fontSize: 13,
                        color: palette.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Role Segmented Tabs (Wearer vs Parent)
                  Container(
                    decoration: BoxDecoration(
                      color: palette.bgSurface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: palette.borderSubtle),
                    ),
                    padding: const EdgeInsets.all(4),
                    child: TabBar(
                      controller: _roleTabController,
                      dividerColor: Colors.transparent,
                      indicatorSize: TabBarIndicatorSize.tab,
                      indicator: BoxDecoration(
                        color: palette.bgCard,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: palette.subtleCardShadow,
                      ),
                      labelColor: palette.accent,
                      unselectedLabelColor: palette.textSecondary,
                      labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                      tabs: const [
                        Tab(
                          height: 42,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.remove_red_eye_rounded, size: 16),
                              SizedBox(width: 6),
                              Text("Wearer Mode"),
                            ],
                          ),
                        ),
                        Tab(
                          height: 42,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.shield_rounded, size: 16),
                              SizedBox(width: 6),
                              Text("Parent Mode"),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Login Form Card
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: palette.bgCard,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: palette.borderSubtle),
                      boxShadow: palette.subtleCardShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _isRegisterMode
                              ? "Create ${_roleTabController.index == 0 ? 'Wearer' : 'Parent'} Account"
                              : "Sign in to ${_roleTabController.index == 0 ? 'Smart Goggles' : 'Parent Portal'}",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: palette.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _roleTabController.index == 0
                              ? "Connect glasses, download Moondream AI, and start HUD"
                              : "Monitor child vitals, live GPS map, and Twilio alerts",
                          style: TextStyle(fontSize: 12, color: palette.textSecondary),
                        ),

                        const SizedBox(height: 18),

                        if (_isRegisterMode) ...[
                          TextField(
                            controller: _nameCtrl,
                            style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14, fontWeight: FontWeight.w600),
                            decoration: InputDecoration(
                              labelText: "Full Name",
                              labelStyle: const TextStyle(color: Color(0xFF475569), fontSize: 13, fontWeight: FontWeight.w700),
                              prefixIcon: const Icon(Icons.person_outline_rounded, color: Color(0xFF4F46E5)),
                              hintText: _roleTabController.index == 0 ? "Alex (Child/Ward)" : "Sarah (Parent/Mom)",
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 2),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14, fontWeight: FontWeight.w600),
                            decoration: InputDecoration(
                              labelText: "Phone Number (for SMS & Calls)",
                              labelStyle: const TextStyle(color: Color(0xFF475569), fontSize: 13, fontWeight: FontWeight.w700),
                              prefixIcon: const Icon(Icons.phone_outlined, color: Color(0xFF4F46E5)),
                              hintText: "+1 (555) 019-2834",
                              filled: true,
                              fillColor: const Color(0xFFF8FAFC),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 2),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14, fontWeight: FontWeight.w600),
                          decoration: InputDecoration(
                            labelText: "Email Address",
                            labelStyle: const TextStyle(color: Color(0xFF475569), fontSize: 13, fontWeight: FontWeight.w700),
                            prefixIcon: const Icon(Icons.email_outlined, color: Color(0xFF4F46E5)),
                            hintText: "you@example.com",
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 2),
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        TextField(
                          controller: _passwordCtrl,
                          obscureText: _obscurePassword,
                          style: const TextStyle(color: Color(0xFF0F172A), fontSize: 14, fontWeight: FontWeight.w600),
                          decoration: InputDecoration(
                            labelText: "Password",
                            labelStyle: const TextStyle(color: Color(0xFF475569), fontSize: 13, fontWeight: FontWeight.w700),
                            prefixIcon: const Icon(Icons.lock_outline_rounded, color: Color(0xFF4F46E5)),
                            suffixIcon: IconButton(
                              icon: Icon(_obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: const Color(0xFF64748B)),
                              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                            ),
                            filled: true,
                            fillColor: const Color(0xFFF8FAFC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 2),
                            ),
                          ),
                        ),

                        if (_errorMessage != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626), size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _errorMessage!,
                                    style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 20),

                        Container(
                          height: 52,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF4F46E5), Color(0xFF4338CA)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF4F46E5).withValues(alpha: 0.35),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: _isLoading ? null : _handleAuth,
                            child: _isLoading
                                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        _isRegisterMode ? "Create Account & Continue" : "Sign In & Continue",
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Colors.white),
                                      ),
                                      const SizedBox(width: 8),
                                      const Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.white),
                                    ],
                                  ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        Center(
                          child: TextButton(
                            onPressed: () => setState(() {
                              _isRegisterMode = !_isRegisterMode;
                              _errorMessage = null;
                            }),
                            child: Text(
                              _isRegisterMode
                                  ? "Already have an account? Sign In"
                                  : "Don't have an account? Sign Up",
                              style: TextStyle(
                                color: palette.accent,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Quick One-Tap Demo Access Box
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: palette.bgCard,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: palette.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.bolt_rounded, color: palette.accent, size: 18),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                "Quick Testing / Instant Demo Access",
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: palette.textPrimary,
                                  letterSpacing: 0.3,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  side: BorderSide(color: palette.accent.withValues(alpha: 0.4)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                onPressed: () => _handleDemoLogin('blind_user'),
                                icon: const Icon(Icons.remove_red_eye_rounded, size: 16),
                                label: const Text("Wearer Demo", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  side: BorderSide(color: palette.accentSecondary.withValues(alpha: 0.4)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                onPressed: () => _handleDemoLogin('caretaker'),
                                icon: const Icon(Icons.shield_rounded, size: 16),
                                label: const Text("Parent Demo", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
