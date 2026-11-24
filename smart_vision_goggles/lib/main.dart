import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/blind_user_provider.dart';
import 'providers/caretaker_provider.dart';
import 'screens/role_selection_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SmartVisionGogglesApp());
}

class SmartVisionGogglesApp extends StatelessWidget {
  const SmartVisionGogglesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => BlindUserProvider()),
        ChangeNotifierProvider(create: (_) => CaretakerProvider()),
      ],
      child: MaterialApp(
        title: 'Smart Vision Goggles & Caretaker Guard',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          primaryColor: const Color(0xFFFBBF24),
          scaffoldBackgroundColor: const Color(0xFF0F172A),
          colorScheme: ColorScheme.dark(
            primary: const Color(0xFFFBBF24),
            secondary: const Color(0xFF38BDF8),
            surface: const Color(0xFF1E293B),
            error: Colors.red.shade400,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFF1E293B),
            elevation: 0,
            iconTheme: IconThemeData(color: Colors.white),
          ),
          useMaterial3: true,
        ),
        home: const RoleSelectionScreen(),
      ),
    );
  }
}
