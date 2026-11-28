import 'package:flutter/material.dart';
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
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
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
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _backendCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isRegister &&
        _selectedRole == 'parent' &&
        _phoneCtrl.text.trim().length < 10) {
      setState(() {
        _error = 'Please enter a valid parent phone number for emergency calls.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final backendUrl = _backendCtrl.text.trim();
      final updatedSettings = widget.settings.copyWith(backendUrl: backendUrl);
      await updatedSettings.save();

      final session = _isRegister
          ? await _authService.register(
              backendUrl: backendUrl,
              name: _nameCtrl.text,
              email: _emailCtrl.text,
              password: _passwordCtrl.text,
              role: _selectedRole,
              phone: _selectedRole == 'parent' ? _phoneCtrl.text.trim() : null,
            )
          : await _authService.login(
              backendUrl: backendUrl,
              email: _emailCtrl.text,
              password: _passwordCtrl.text,
              role: _selectedRole,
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
    final accent = isParent ? AppColors.parentPrimary : AppColors.primary;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: isParent
                          ? KeyedSubtree(
                              key: const ValueKey('parent'),
                              child: AppSvgs.parentChildLink(
                                accent: accent,
                                size: 48,
                              ),
                            )
                          : KeyedSubtree(
                              key: const ValueKey('user'),
                              child: AppSvgs.smartGlassesHero(
                                accent: accent,
                                size: 48,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Vision Assist',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                      letterSpacing: -0.7,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Smart Glasses & Caregiver Companion',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.inkSecondary,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 24),

                  AppCard(
                    padding: const EdgeInsets.all(20),
                    radius: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Segmented Role Switcher
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceInput,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _RoleTab(
                                  selected: !isParent,
                                  label: 'User (Glasses)',
                                  onTap: () =>
                                      setState(() => _selectedRole = 'user'),
                                ),
                              ),
                              Expanded(
                                child: _RoleTab(
                                  selected: isParent,
                                  label: 'Parent',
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            margin: const EdgeInsets.only(bottom: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                color: AppColors.red,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),

                        AnimatedSize(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOut,
                          child: _isRegister
                              ? Column(
                                  children: [
                                    Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 12),
                                      child: TextField(
                                        controller: _nameCtrl,
                                        decoration: InputDecoration(
                                          labelText: isParent
                                              ? 'Parent Name'
                                              : 'User Name',
                                        ),
                                      ),
                                    ),
                                    if (isParent)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 12),
                                        child: TextField(
                                          controller: _phoneCtrl,
                                          keyboardType: TextInputType.phone,
                                          decoration: const InputDecoration(
                                            labelText: 'Parent Phone Number',
                                            hintText: 'e.g. 9624625899',
                                          ),
                                        ),
                                      ),
                                  ],
                                )
                              : const SizedBox.shrink(),
                        ),

                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(labelText: 'Email'),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _passwordCtrl,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? LucideIcons.eye
                                    : LucideIcons.eyeOff,
                                size: 18,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _backendCtrl,
                          style: AppTheme.mono(fontSize: 13),
                          decoration: const InputDecoration(
                            labelText: 'Backend Server URL',
                            hintText: 'http://localhost:5000',
                          ),
                        ),
                        const SizedBox(height: 20),

                        FilledButton(
                          onPressed: _loading ? null : _submit,
                          style: FilledButton.styleFrom(backgroundColor: accent),
                          child: _loading
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  _isRegister
                                      ? (isParent
                                          ? 'Create Parent Account'
                                          : 'Create User Account')
                                      : (isParent
                                          ? 'Sign In as Parent'
                                          : 'Sign In as User'),
                                ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: TextButton(
                      onPressed: () {
                        setState(() {
                          _isRegister = !_isRegister;
                          _error = null;
                        });
                      },
                      child: Text(
                        _isRegister
                            ? 'Already have an account? Sign in'
                            : 'New here? Create an account',
                        style: TextStyle(
                          color: accent,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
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

class _RoleTab extends StatelessWidget {
  final bool selected;
  final String label;
  final VoidCallback onTap;

  const _RoleTab({
    required this.selected,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.ink : AppColors.inkSecondary,
          ),
        ),
      ),
    );
  }
}
