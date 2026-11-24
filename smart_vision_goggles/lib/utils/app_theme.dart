import 'package:flutter/material.dart';

class AppTheme {
  // Brand Colors
  static const Color bgDark = Color(0xFF0A0F1D);
  static const Color bgCard = Color(0xFF131C2E);
  static const Color bgCardElevated = Color(0xFF1B273F);
  static const Color bgSurface = Color(0xFF101726);

  // Accents
  static const Color amberAccent = Color(0xFFFBBF24);
  static const Color amberGlow = Color(0xFFF59E0B);
  static const Color cyanAccent = Color(0xFF38BDF8);
  static const Color cyanGlow = Color(0xFF0284C7);
  static const Color emeraldAccent = Color(0xFF10B981);
  static const Color roseAlert = Color(0xFFEF4444);
  static const Color roseAlertBg = Color(0xFF7F1D1D);

  // Borders & Dividers
  static final Color borderSubtle = Colors.white.withValues(alpha: 0.08);
  static final Color borderMedium = Colors.white.withValues(alpha: 0.15);
  static final Color borderGlowAmber = amberAccent.withValues(alpha: 0.35);
  static final Color borderGlowCyan = cyanAccent.withValues(alpha: 0.35);

  // Gradients
  static const LinearGradient amberGradient = LinearGradient(
    colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient cyanGradient = LinearGradient(
    colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient darkCardGradient = LinearGradient(
    colors: [Color(0xFF1A2338), Color(0xFF111827)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient alertGradient = LinearGradient(
    colors: [Color(0xFFDC2626), Color(0xFF991B1B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ThemeData
  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      primaryColor: amberAccent,
      scaffoldBackgroundColor: bgDark,
      colorScheme: ColorScheme.dark(
        primary: amberAccent,
        secondary: cyanAccent,
        surface: bgCard,
        error: roseAlert,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bgDark,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: Colors.white),
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: bgCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderSubtle),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bgSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 14),
        labelStyle: const TextStyle(color: Colors.white70, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: cyanAccent, width: 1.5),
        ),
      ),
      useMaterial3: true,
    );
  }
}
