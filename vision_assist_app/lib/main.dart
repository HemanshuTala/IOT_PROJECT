import 'package:flutter/material.dart';
import 'models/app_settings.dart';
import 'screens/auth_screen.dart';
import 'screens/link_user_screen.dart';
import 'screens/parent_home_screen.dart';
import 'screens/user_home_screen.dart';
import 'services/auth_service.dart';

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
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
          brightness: Brightness.light,
          surface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF0F172A),
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.white,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
        ),
      ),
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

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_session == null) {
      return AuthScreen(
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
          session: _session!,
          onLinked: (updated) => setState(() => _session = updated),
          onLogout: _logout,
        );
      }
      return ParentHomeScreen(
        session: _session!,
        onSessionUpdated: (updated) => setState(() => _session = updated),
        onLogout: _logout,
      );
    }

    return UserHomeScreen(
      session: _session!,
      initialSettings: _settings,
      onLogout: _logout,
    );
  }
}
