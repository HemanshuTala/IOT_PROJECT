import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'models/app_settings.dart';
import 'screens/auth_screen.dart';
import 'screens/link_user_screen.dart';
import 'screens/parent_home_screen.dart';
import 'screens/user_home_screen.dart';
import 'services/auth_service.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const VisionAssistApp());
}

class VisionAssistApp extends StatelessWidget {
  const VisionAssistApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Vision Assist',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const AppRoot(),
    );
  }
}

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  final _authService = AuthService();
  AppSettings _settings = const AppSettings();
  AuthSession? _session;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    _settings = await AppSettings.load();
    _session = await _authService.loadSavedSession();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _logout() async {
    await _authService.logout();
    if (mounted) setState(() => _session = null);
  }

  Widget _buildBody() {
    if (_loading) {
      return Scaffold(
        key: const ValueKey('loading'),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.userAccentSoft,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.userAccentBorder),
                ),
                child: const Icon(
                  LucideIcons.glasses,
                  size: 36,
                  color: AppColors.userAccent,
                ),
              )
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .scale(
                    begin: const Offset(0.95, 0.95),
                    end: const Offset(1.05, 1.05),
                    duration: 900.ms,
                  ),
              const SizedBox(height: 16),
              const Text(
                'Vision Assist',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            ],
          ),
        ),
      );
    }

    if (_session == null) {
      return AuthScreen(
        key: const ValueKey('auth'),
        settings: _settings,
        onAuthenticated: (session, updatedSettings) {
          setState(() {
            _session = session;
            _settings = updatedSettings;
          });
        },
      );
    }

    if (_session!.account.isParent) {
      if (_session!.account.linkedUserId == null) {
        return LinkUserScreen(
          key: const ValueKey('link'),
          session: _session!,
          onLinked: (updated) => setState(() => _session = updated),
          onLogout: _logout,
        );
      }
      return ParentHomeScreen(
        key: const ValueKey('parent_home'),
        session: _session!,
        onSessionUpdated: (updated) => setState(() => _session = updated),
        onLogout: _logout,
      );
    }

    return UserHomeScreen(
      key: const ValueKey('user_home'),
      session: _session!,
      initialSettings: _settings,
      onLogout: _logout,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: _buildBody(),
    );
  }
}
