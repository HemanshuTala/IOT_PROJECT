import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/app_settings.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_svgs.dart';
import '../widgets/ui_components.dart';

class AuthScreen extends StatefulWidget {
  final AppSettings settings;
  final void Function(AuthSession session, AppSettings updatedSettings)
      onAuthenticated;

  const AuthScreen({
    super.key,
    required this.settings,
    required this.onAuthenticated,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _authService = AuthService();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  late TextEditingController _backendCtrl;

  String _selectedRole = 'user'; // 'user' or 'parent'
  bool _isRegister = false;
  bool _obscurePassword = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _backendCtrl = TextEditingController(text: widget.settings.backendUrl);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _phoneCtrl.dispose();
    _backendCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final isParentRole = _selectedRole == 'parent';
      final backendUrl = _backendCtrl.text.trim();
      final phone = isParentRole ? _phoneCtrl.text.trim() : '';
      final updatedSettings = widget.settings.copyWith(
        backendUrl: backendUrl,
        emergencyPhone: isParentRole ? '' : widget.settings.emergencyPhone,
      );
      await updatedSettings.save();

      final session = _isRegister
          ? await _authService.register(
              backendUrl: backendUrl,
              name: _nameCtrl.text,
              email: _emailCtrl.text,
              password: _passwordCtrl.text,
              role: _selectedRole,
              phone: phone,
            )
          : await _authService.login(
              backendUrl: backendUrl,
              email: _emailCtrl.text,
              password: _passwordCtrl.text,
              role: _selectedRole,
              phone: phone,
            );

      widget.onAuthenticated(session, updatedSettings);
    } catch (e) {
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isParent = _selectedRole == 'parent';
    final accent = isParent ? AppColors.parentAccent : AppColors.userAccent;
    final accentSoft =
        isParent ? AppColors.parentAccentSoft : AppColors.userAccentSoft;
    final accentBorder =
        isParent ? AppColors.parentAccentBorder : AppColors.userAccentBorder;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Brand Hero
                  Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: accentSoft,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: accentBorder),
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: 0.10),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: isParent
                            ? KeyedSubtree(
                                key: const ValueKey('parent'),
                                child: AppSvgs.parentChildLink(
                                  accent: accent,
                                  size: 44,
                                ),
                              )
                            : KeyedSubtree(
                                key: const ValueKey('user'),
                                child: AppSvgs.smartGlassesHero(
                                  accent: accent,
                                  size: 44,
                                ),
                              ),
                      ),
                    ),
                  )
                      .animate()
                      .fadeIn(duration: 350.ms)
                      .scale(begin: const Offset(0.9, 0.9)),
                  const SizedBox(height: 16),
                  const Text(
                    'Vision Assist',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.7,
                    ),
                  ).animate().fadeIn(delay: 80.ms, duration: 350.ms),
                  const SizedBox(height: 6),
                  const Text(
                    'Smart Glasses & Caregiver Companion',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ).animate().fadeIn(delay: 140.ms, duration: 350.ms),
                  const SizedBox(height: 24),

                  // Form Card
                  SurfaceCard(
                    padding: const EdgeInsets.all(20),
                    borderRadius: 22,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Role Selector Pill
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _RoleOption(
                                  selected: !isParent,
                                  icon: LucideIcons.glasses,
                                  label: 'User (Glasses)',
                                  accent: AppColors.userAccent,
                                  onTap: () =>
                                      setState(() => _selectedRole = 'user'),
                                ),
                              ),
                              Expanded(
                                child: _RoleOption(
                                  selected: isParent,
                                  icon: LucideIcons.heartHandshake,
                                  label: 'Parent',
                                  accent: AppColors.parentAccent,
                                  onTap: () =>
                                      setState(() => _selectedRole = 'parent'),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        if (_error != null)
                          Container(
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: AppColors.dangerSoft,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.dangerBorder),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  LucideIcons.circleAlert,
                                  size: 18,
                                  color: AppColors.danger,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _error!,
                                    style: const TextStyle(
                                      color: AppColors.dangerDark,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ).animate().fadeIn(duration: 200.ms).shakeX(hz: 3, amount: 3),

                        AnimatedSize(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          child: _isRegister
                              ? Padding(
                                  padding: const EdgeInsets.only(bottom: 14),
                                  child: TextField(
                                    controller: _nameCtrl,
                                    decoration: InputDecoration(
                                      labelText:
                                          isParent ? 'Parent Name' : 'User Name',
                                      prefixIcon: const Icon(
                                        LucideIcons.user,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),

                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email Address',
                            prefixIcon: Icon(LucideIcons.mail, size: 18),
                          ),
                        ),
                        if (isParent) ...[
                          const SizedBox(height: 14),
                          TextField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Parent Phone Number (for SOS SMS & Call)',
                              hintText: '+919876543210',
                              prefixIcon: Icon(LucideIcons.phone, size: 18),
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        TextField(
                          controller: _passwordCtrl,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(LucideIcons.lock, size: 18),
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? LucideIcons.eye
                                    : LucideIcons.eyeOff,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _backendCtrl,
                          style: AppTheme.mono(fontSize: 13),
                          decoration: const InputDecoration(
                            labelText: 'Backend Server URL',
                            hintText: 'http://localhost:5000',
                            prefixIcon: Icon(LucideIcons.server, size: 18),
                          ),
                        ),
                        const SizedBox(height: 22),

                        FilledButton(
                          onPressed: _loading ? null : _submit,
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          child: _loading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _isRegister
                                          ? (isParent
                                              ? 'Create Parent Account'
                                              : 'Create User Account')
                                          : (isParent
                                              ? 'Sign In as Parent'
                                              : 'Sign In as User'),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(LucideIcons.arrowRight, size: 18),
                                  ],
                                ),
                        ),
                      ],
                    ),
                  )
                      .animate()
                      .fadeIn(delay: 180.ms, duration: 380.ms)
                      .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic),
                  const SizedBox(height: 14),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _isRegister = !_isRegister;
                        _error = null;
                      });
                    },
                    child: Text(
                      _isRegister
                          ? 'Already have an account? Sign In'
                          : 'New here? Create an account',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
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

class _RoleOption extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  const _RoleOption({
    required this.selected,
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? AppColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.textPrimary.withValues(alpha: 0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? accent : AppColors.textMuted,
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? AppColors.textPrimary : AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
