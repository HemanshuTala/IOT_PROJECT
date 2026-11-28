import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_svgs.dart';
import '../widgets/ui_components.dart';

class LinkUserScreen extends StatefulWidget {
  final AuthSession session;
  final void Function(AuthSession updated) onLinked;
  final VoidCallback onLogout;

  const LinkUserScreen({
    super.key,
    required this.session,
    required this.onLinked,
    required this.onLogout,
  });

  @override
  State<LinkUserScreen> createState() => _LinkUserScreenState();
}

class _LinkUserScreenState extends State<LinkUserScreen> {
  final _authService = AuthService();
  final _codeCtrl = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _link() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final input = _codeCtrl.text.trim();
      final isEmail = input.contains('@');
      final updated = await _authService.linkUser(
        session: widget.session,
        pairingCode: isEmail ? null : input,
        userEmail: isEmail ? input : null,
      );
      widget.onLinked(updated);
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Connect to User'),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.logOut, size: 20),
            onPressed: widget.onLogout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: SurfaceCard(
              padding: const EdgeInsets.all(24),
              borderRadius: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppColors.parentAccentSoft,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.parentAccentBorder),
                      ),
                      child: AppSvgs.parentChildLink(
                        accent: AppColors.parentAccent,
                        size: 48,
                      ),
                    ),
                  ).animate().fadeIn(duration: 300.ms).scale(begin: const Offset(0.9, 0.9)),
                  const SizedBox(height: 18),
                  const Text(
                    'Link with User Glasses',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Enter the 6-character Pairing Code shown on the User side, or enter the user\'s email address.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 22),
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
                              ),
                            ),
                          ),
                        ],
                      ),
                    ).animate().fadeIn().shakeX(hz: 3, amount: 3),
                  TextField(
                    controller: _codeCtrl,
                    textCapitalization: TextCapitalization.characters,
                    style: AppTheme.mono(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.2,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Pairing Code or User Email',
                      hintText: 'VA4821',
                      prefixIcon: Icon(LucideIcons.link, size: 18),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _loading ? null : _link,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.parentAccent,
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
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(LucideIcons.link2, size: 18),
                              SizedBox(width: 8),
                              Text('Connect Now'),
                            ],
                          ),
                  ),
                ],
              ),
            )
                .animate()
                .fadeIn(duration: 350.ms)
                .slideY(begin: 0.05, end: 0, curve: Curves.easeOutCubic),
          ),
        ),
      ),
    );
  }
}
