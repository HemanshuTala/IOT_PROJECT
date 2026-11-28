import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_svgs.dart';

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
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Connect to User'),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.logOut, size: 19),
            onPressed: widget.onLogout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: AppSvgs.parentChildLink(
                    accent: AppColors.parentPrimary,
                    size: 40,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Link with User Glasses',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Enter the 6-character pairing code shown on the User side, or enter their email address.',
                  style: TextStyle(
                    color: AppColors.inkSecondary,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 22),
                if (_error != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        color: AppColors.red,
                        fontSize: 13,
                      ),
                    ),
                  ),
                TextField(
                  controller: _codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  style: AppTheme.mono(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Pairing Code or User Email',
                    hintText: 'VA4821',
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: _loading ? null : _link,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.parentPrimary,
                  ),
                  child: _loading
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Connect'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
