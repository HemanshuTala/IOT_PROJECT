import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/blind_user_provider.dart';
import 'providers/caretaker_provider.dart';
import 'screens/role_selection_screen.dart';
import 'utils/app_theme.dart';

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
        ChangeNotifierProvider(create: (_) => ThemeController()),
        ChangeNotifierProvider(create: (_) => BlindUserProvider()),
        ChangeNotifierProvider(create: (_) => CaretakerProvider()),
      ],
      child: Consumer<ThemeController>(
        builder: (context, themeController, _) {
          return MaterialApp(
            title: 'ThirdEye Assistive Vision & Caretaker Guard',
            debugShowCheckedModeBanner: false,
            theme: themeController.themeData,
            home: const RoleSelectionScreen(),
          );
        },
      ),
    );
  }
}
