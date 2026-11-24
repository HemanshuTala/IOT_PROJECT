import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ThemePreset {
  lightCleanSlate,   // Modern Professional Slate & Indigo (Default Light)
  lightHealthTeal,   // Medical Health Teal & Emerald Light
  lightWarmAmber,    // Warm Amber & Gold Light
  tacticalDark,      // OLED High-Contrast Dark
}

extension ThemePresetExtension on ThemePreset {
  String get id {
    switch (this) {
      case ThemePreset.lightCleanSlate:
        return 'light_clean_slate';
      case ThemePreset.lightHealthTeal:
        return 'light_health_teal';
      case ThemePreset.lightWarmAmber:
        return 'light_warm_amber';
      case ThemePreset.tacticalDark:
        return 'tactical_dark';
    }
  }

  String get displayName {
    switch (this) {
      case ThemePreset.lightCleanSlate:
        return 'Professional Slate Light';
      case ThemePreset.lightHealthTeal:
        return 'Bio-Guardian Teal Light';
      case ThemePreset.lightWarmAmber:
        return 'Warm Daylight Amber';
      case ThemePreset.tacticalDark:
        return 'OLED High Contrast Dark';
    }
  }

  String get description {
    switch (this) {
      case ThemePreset.lightCleanSlate:
        return 'Clean white cards, soft slate shadows, and crisp sapphire accents';
      case ThemePreset.lightHealthTeal:
        return 'Airy clinical health styling with soothing mint and teal';
      case ThemePreset.lightWarmAmber:
        return 'Soft cream backdrop with warm high-contrast gold accents';
      case ThemePreset.tacticalDark:
        return 'Deep OLED dark mode with tactical gold for maximum battery efficiency';
    }
  }

  static ThemePreset fromId(String? id) {
    switch (id) {
      case 'light_health_teal':
        return ThemePreset.lightHealthTeal;
      case 'light_warm_amber':
        return ThemePreset.lightWarmAmber;
      case 'tactical_dark':
      case 'tactical_amber':
        return ThemePreset.tacticalDark;
      case 'light_clean_slate':
      default:
        return ThemePreset.lightCleanSlate;
    }
  }
}

class AppThemePalette {
  final ThemePreset preset;
  final bool isLight;

  final Color bgDark; // Main scaffold background
  final Color bgCard; // Card surface
  final Color bgCardElevated;
  final Color bgSurface;
  final Color bgGlass;

  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  final Color accent;
  final Color accentGlow;
  final Color accentSecondary;
  final Color accentSecondaryGlow;

  final Color successEmerald;
  final Color alertRed;
  final Color alertRedBg;

  final LinearGradient primaryGradient;
  final LinearGradient accentGradient;
  final LinearGradient cardGradient;
  final LinearGradient alertGradient;

  const AppThemePalette({
    required this.preset,
    required this.isLight,
    required this.bgDark,
    required this.bgCard,
    required this.bgCardElevated,
    required this.bgSurface,
    required this.bgGlass,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentGlow,
    required this.accentSecondary,
    required this.accentSecondaryGlow,
    required this.successEmerald,
    required this.alertRed,
    required this.alertRedBg,
    required this.primaryGradient,
    required this.accentGradient,
    required this.cardGradient,
    required this.alertGradient,
  });

  Color get borderSubtle => isLight
      ? const Color(0xFFE2E8F0) // Slate 200
      : Colors.white.withValues(alpha: 0.09);

  Color get border => borderSubtle;

  Color get borderMedium => isLight
      ? const Color(0xFFCBD5E1) // Slate 300
      : Colors.white.withValues(alpha: 0.18);

  Color get borderGlow => accent.withValues(alpha: isLight ? 0.35 : 0.40);
  Color get borderGlowSecondary => accentSecondary.withValues(alpha: isLight ? 0.30 : 0.35);

  List<BoxShadow> get glowShadow => [
        BoxShadow(
          color: accent.withValues(alpha: isLight ? 0.16 : 0.32),
          blurRadius: 16,
          spreadRadius: 1,
          offset: const Offset(0, 4),
        ),
      ];

  List<BoxShadow> get subtleCardShadow => isLight
      ? [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.05),
            blurRadius: 16,
            spreadRadius: 0,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.02),
            blurRadius: 4,
            spreadRadius: 0,
            offset: const Offset(0, 1),
          ),
        ]
      : [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ];
}

class AppTheme {
  // 1. PROFESSIONAL SLATE LIGHT (Default & Recommended)
  static const AppThemePalette lightCleanSlatePalette = AppThemePalette(
    preset: ThemePreset.lightCleanSlate,
    isLight: true,
    bgDark: Color(0xFFF8FAFC),         // Slate 50 (Soft, ultra clean)
    bgCard: Color(0xFFFFFFFF),         // Pure White Cards
    bgCardElevated: Color(0xFFFFFFFF),
    bgSurface: Color(0xFFF1F5F9),      // Slate 100 Input/Surface
    bgGlass: Color(0xF2FFFFFF),
    textPrimary: Color(0xFF0F172A),    // Slate 900
    textSecondary: Color(0xFF475569),  // Slate 600
    textMuted: Color(0xFF94A3B8),      // Slate 400
    accent: Color(0xFF4F46E5),         // Electric Indigo / Sapphire
    accentGlow: Color(0xFF6366F1),
    accentSecondary: Color(0xFF0284C7),// Ocean Sky Blue
    accentSecondaryGlow: Color(0xFF38BDF8),
    successEmerald: Color(0xFF059669), // Vibrant Emerald
    alertRed: Color(0xFFDC2626),       // Crimson Alert
    alertRedBg: Color(0xFFFEF2F2),     // Soft Rose Pastel
    primaryGradient: LinearGradient(
      colors: [Color(0xFF4F46E5), Color(0xFF3730A3)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardGradient: LinearGradient(
      colors: [Color(0xFFFFFFFF), Color(0xFFF8FAFC)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    alertGradient: LinearGradient(
      colors: [Color(0xFFDC2626), Color(0xFFB91C1C)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  );

  // 2. BIO-GUARDIAN TEAL LIGHT
  static const AppThemePalette lightHealthTealPalette = AppThemePalette(
    preset: ThemePreset.lightHealthTeal,
    isLight: true,
    bgDark: Color(0xFFF0FDF4),         // Mint 50
    bgCard: Color(0xFFFFFFFF),
    bgCardElevated: Color(0xFFFFFFFF),
    bgSurface: Color(0xFFDCFCE7),      // Mint 100
    bgGlass: Color(0xF2FFFFFF),
    textPrimary: Color(0xFF064E3B),    // Deep Forest Slate
    textSecondary: Color(0xFF166534),  // Green 800
    textMuted: Color(0xFF65A30D),
    accent: Color(0xFF0D9488),         // Clinical Teal
    accentGlow: Color(0xFF14B8A6),
    accentSecondary: Color(0xFF059669),// Emerald
    accentSecondaryGlow: Color(0xFF10B981),
    successEmerald: Color(0xFF059669),
    alertRed: Color(0xFFE11D48),
    alertRedBg: Color(0xFFFFF1F2),
    primaryGradient: LinearGradient(
      colors: [Color(0xFF0D9488), Color(0xFF0F766E)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFF059669), Color(0xFF047857)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardGradient: LinearGradient(
      colors: [Color(0xFFFFFFFF), Color(0xFFF0FDF4)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    alertGradient: LinearGradient(
      colors: [Color(0xFFE11D48), Color(0xFFBE123C)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  );

  // 3. WARM DAYLIGHT AMBER LIGHT
  static const AppThemePalette lightWarmAmberPalette = AppThemePalette(
    preset: ThemePreset.lightWarmAmber,
    isLight: true,
    bgDark: Color(0xFFFFFBEB),         // Amber 50
    bgCard: Color(0xFFFFFFFF),
    bgCardElevated: Color(0xFFFFFFFF),
    bgSurface: Color(0xFFFEF3C7),      // Amber 100
    bgGlass: Color(0xF2FFFFFF),
    textPrimary: Color(0xFF451A03),    // Amber 950
    textSecondary: Color(0xFF78350F),  // Amber 800
    textMuted: Color(0xFFB45309),
    accent: Color(0xFFD97706),         // Honey Amber
    accentGlow: Color(0xFFF59E0B),
    accentSecondary: Color(0xFFEA580C),// Orange
    accentSecondaryGlow: Color(0xFFF97316),
    successEmerald: Color(0xFF059669),
    alertRed: Color(0xFFDC2626),
    alertRedBg: Color(0xFFFEF2F2),
    primaryGradient: LinearGradient(
      colors: [Color(0xFFD97706), Color(0xFFB45309)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFFEA580C), Color(0xFFC2410C)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardGradient: LinearGradient(
      colors: [Color(0xFFFFFFFF), Color(0xFFFFFBEB)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    alertGradient: LinearGradient(
      colors: [Color(0xFFDC2626), Color(0xFFB91C1C)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  );

  // 4. OLED HIGH CONTRAST DARK (Optional Accessibility Mode)
  static const AppThemePalette tacticalDarkPalette = AppThemePalette(
    preset: ThemePreset.tacticalDark,
    isLight: false,
    bgDark: Color(0xFF090D16),
    bgCard: Color(0xFF131B2E),
    bgCardElevated: Color(0xFF1E293B),
    bgSurface: Color(0xFF0F172A),
    bgGlass: Color(0x99131B2E),
    textPrimary: Colors.white,
    textSecondary: Color(0xFF94A3B8),
    textMuted: Color(0xFF64748B),
    accent: Color(0xFF38BDF8),
    accentGlow: Color(0xFF0284C7),
    accentSecondary: Color(0xFFF59E0B),
    accentSecondaryGlow: Color(0xFFFBBF24),
    successEmerald: Color(0xFF10B981),
    alertRed: Color(0xFFEF4444),
    alertRedBg: Color(0xFF5B1111),
    primaryGradient: LinearGradient(
      colors: [Color(0xFF0284C7), Color(0xFF0369A1)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardGradient: LinearGradient(
      colors: [Color(0xFF131B2E), Color(0xFF0D1424)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    alertGradient: LinearGradient(
      colors: [Color(0xFFDC2626), Color(0xFF991B1B)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  );

  static AppThemePalette getPalette(ThemePreset preset) {
    switch (preset) {
      case ThemePreset.lightHealthTeal:
        return lightHealthTealPalette;
      case ThemePreset.lightWarmAmber:
        return lightWarmAmberPalette;
      case ThemePreset.tacticalDark:
        return tacticalDarkPalette;
      case ThemePreset.lightCleanSlate:
        return lightCleanSlatePalette;
    }
  }

  // --- THEMEDATA GENERATOR ---
  static ThemeData createThemeData(ThemePreset preset) {
    final p = getPalette(preset);
    final isL = p.isLight;

    final baseTextTheme = isL
        ? ThemeData.light().textTheme
        : ThemeData.dark().textTheme;

    final textTheme = GoogleFonts.plusJakartaSansTextTheme(baseTextTheme).copyWith(
      displayLarge: GoogleFonts.plusJakartaSans(
        color: p.textPrimary,
        fontSize: 32,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.5,
      ),
      displayMedium: GoogleFonts.plusJakartaSans(
        color: p.textPrimary,
        fontSize: 26,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
      ),
      headlineMedium: GoogleFonts.plusJakartaSans(
        color: p.textPrimary,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
      ),
      titleLarge: GoogleFonts.plusJakartaSans(
        color: p.textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: GoogleFonts.plusJakartaSans(
        color: p.textPrimary,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: GoogleFonts.plusJakartaSans(
        color: p.textPrimary,
        fontSize: 15,
        fontWeight: FontWeight.w500,
        height: 1.5,
      ),
      bodyMedium: GoogleFonts.plusJakartaSans(
        color: p.textSecondary,
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.4,
      ),
      labelLarge: GoogleFonts.plusJakartaSans(
        color: p.textPrimary,
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.3,
      ),
    );

    return ThemeData(
      brightness: isL ? Brightness.light : Brightness.dark,
      primaryColor: p.accent,
      scaffoldBackgroundColor: p.bgDark,
      textTheme: textTheme,
      colorScheme: isL
          ? ColorScheme.light(
              primary: p.accent,
              secondary: p.accentSecondary,
              surface: p.bgCard,
              error: p.alertRed,
            )
          : ColorScheme.dark(
              primary: p.accent,
              secondary: p.accentSecondary,
              surface: p.bgCard,
              error: p.alertRed,
            ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.bgCard,
        elevation: 0,
        centerTitle: false,
        scrolledUnderElevation: 1,
        shadowColor: const Color(0xFF0F172A).withValues(alpha: 0.06),
        iconTheme: IconThemeData(color: p.textPrimary),
        titleTextStyle: GoogleFonts.plusJakartaSans(
          color: p.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: p.bgCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.borderSubtle),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.bgSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: TextStyle(color: p.textMuted, fontSize: 14),
        labelStyle: TextStyle(color: p.textSecondary, fontSize: 14, fontWeight: FontWeight.w600),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: p.accent, width: 2.0),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: Colors.white,
          textStyle: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            letterSpacing: 0.4,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: isL ? 1 : 2,
        ),
      ),
      useMaterial3: true,
    );
  }

  static ThemeData get lightTheme => createThemeData(ThemePreset.lightCleanSlate);
  static ThemeData get darkTheme => createThemeData(ThemePreset.tacticalDark);

  // Backward compatibility static aliases
  static Color get bgDark => lightCleanSlatePalette.bgDark;
  static Color get bgCard => lightCleanSlatePalette.bgCard;
  static Color get bgCardElevated => lightCleanSlatePalette.bgCardElevated;
  static Color get bgSurface => lightCleanSlatePalette.bgSurface;
  static const Color amberAccent = Color(0xFFD97706);
  static const Color amberGlow = Color(0xFFF59E0B);
  static const Color cyanAccent = Color(0xFF0284C7);
  static const Color cyanGlow = Color(0xFF38BDF8);
  static const Color emeraldAccent = Color(0xFF059669);
  static const Color roseAlert = Color(0xFFDC2626);
  static const Color roseAlertBg = Color(0xFFFEF2F2);
  static Color get borderSubtle => lightCleanSlatePalette.borderSubtle;
  static Color get borderMedium => lightCleanSlatePalette.borderMedium;
  static Color get borderGlowAmber => lightCleanSlatePalette.borderGlow;
  static Color get borderGlowCyan => lightCleanSlatePalette.borderGlowSecondary;
  static LinearGradient get amberGradient => lightCleanSlatePalette.primaryGradient;
  static LinearGradient get cyanGradient => lightCleanSlatePalette.accentGradient;
  static LinearGradient get darkCardGradient => lightCleanSlatePalette.cardGradient;
  static LinearGradient get alertGradient => lightCleanSlatePalette.alertGradient;

  // --- STYLING HELPERS ---
  static TextStyle monoStyle({
    Color? color,
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w600,
    double letterSpacing = 0.5,
  }) {
    return GoogleFonts.jetBrainsMono(
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle titleStyle({
    Color? color,
    double fontSize = 20,
    FontWeight fontWeight = FontWeight.w800,
    double letterSpacing = 0.2,
  }) {
    return GoogleFonts.plusJakartaSans(
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
    );
  }
}

// --- CONTROLLER FOR RUNTIME THEME SWITCHING ---
class ThemeController extends ChangeNotifier {
  ThemePreset _currentPreset = ThemePreset.lightCleanSlate;

  ThemePreset get currentPreset => _currentPreset;
  AppThemePalette get palette => AppTheme.getPalette(_currentPreset);
  ThemeData get themeData => AppTheme.createThemeData(_currentPreset);

  ThemeController() {
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final savedId = prefs.getString('theme_name');
    if (savedId == null || savedId == 'tactical_dark' || savedId == 'tactical_amber') {
      _currentPreset = ThemePreset.lightCleanSlate;
      await prefs.setString('theme_name', ThemePreset.lightCleanSlate.id);
    } else {
      _currentPreset = ThemePresetExtension.fromId(savedId);
    }
    notifyListeners();
  }

  Future<void> setPreset(ThemePreset preset) async {
    if (_currentPreset == preset) return;
    _currentPreset = preset;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme_name', preset.id);
  }

  void cycleNext() {
    final values = ThemePreset.values;
    final nextIndex = (_currentPreset.index + 1) % values.length;
    setPreset(values[nextIndex]);
  }
}
