import 'package:flutter/material.dart';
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
      return const Scaffold(
        key: ValueKey('loading'),
        backgroundColor: AppColors.surface,
        body: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.2),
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
      duration: const Duration(milliseconds: 250),
      child: _buildBody(),
    );
  }
}
