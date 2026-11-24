import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ThemePreset {
  tacticalAmber,
  neonCyan,
  emeraldShield,
  amethystViolet,
}

extension ThemePresetExtension on ThemePreset {
  String get id {
    switch (this) {
      case ThemePreset.tacticalAmber:
        return 'tactical_amber';
      case ThemePreset.neonCyan:
        return 'neon_cyan';
      case ThemePreset.emeraldShield:
        return 'emerald_shield';
      case ThemePreset.amethystViolet:
        return 'amethyst_violet';
    }
  }

  String get displayName {
    switch (this) {
      case ThemePreset.tacticalAmber:
        return 'Tactical Amber';
      case ThemePreset.neonCyan:
        return 'Neon Cyber Cyan';
      case ThemePreset.emeraldShield:
        return 'Bio-Guardian Emerald';
      case ThemePreset.amethystViolet:
        return 'Quantum Amethyst';
    }
  }

  String get description {
    switch (this) {
      case ThemePreset.tacticalAmber:
        return 'High contrast OLED amber gold for low-vision clarity';
      case ThemePreset.neonCyan:
        return 'Futuristic cyber HUD with electric cyan & deep space navy';
      case ThemePreset.emeraldShield:
        return 'Clinical bio-guardian styling with soothing jade green';
      case ThemePreset.amethystViolet:
        return 'Next-gen Moondream neural AI with radiant ultraviolet';
    }
  }

  static ThemePreset fromId(String? id) {
    switch (id) {
      case 'neon_cyan':
        return ThemePreset.neonCyan;
      case 'emerald_shield':
        return ThemePreset.emeraldShield;
      case 'amethyst_violet':
        return ThemePreset.amethystViolet;
      case 'tactical_amber':
      default:
        return ThemePreset.tacticalAmber;
    }
  }
}

class AppThemePalette {
  final ThemePreset preset;
  final Color bgDark;
  final Color bgCard;
  final Color bgCardElevated;
  final Color bgSurface;
  final Color bgGlass;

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
    required this.bgDark,
    required this.bgCard,
    required this.bgCardElevated,
    required this.bgSurface,
    required this.bgGlass,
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

  Color get borderSubtle => Colors.white.withValues(alpha: 0.09);
  Color get borderMedium => Colors.white.withValues(alpha: 0.18);
  Color get borderGlow => accent.withValues(alpha: 0.40);
  Color get borderGlowSecondary => accentSecondary.withValues(alpha: 0.35);

  List<BoxShadow> get glowShadow => [
        BoxShadow(
          color: accent.withValues(alpha: 0.32),
          blurRadius: 18,
          spreadRadius: 1,
          offset: const Offset(0, 4),
        ),
      ];

  List<BoxShadow> get subtleCardShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.45),
          blurRadius: 14,
          offset: const Offset(0, 6),
        ),
      ];
}

class AppTheme {
  // --- PALETTES ---
  static const AppThemePalette tacticalAmberPalette = AppThemePalette(
    preset: ThemePreset.tacticalAmber,
    bgDark: Color(0xFF070A10),
    bgCard: Color(0xFF111726),
    bgCardElevated: Color(0xFF1A2338),
    bgSurface: Color(0xFF0C121E),
    bgGlass: Color(0x99111726),
    accent: Color(0xFFF59E0B),
    accentGlow: Color(0xFFFBBF24),
    accentSecondary: Color(0xFF0284C7),
    accentSecondaryGlow: Color(0xFF38BDF8),
    successEmerald: Color(0xFF10B981),
    alertRed: Color(0xFFEF4444),
    alertRedBg: Color(0xFF5B1111),
    primaryGradient: LinearGradient(
      colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFFFBBF24), Color(0xFFF59E0B)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardGradient: LinearGradient(
      colors: [Color(0xFF151D30), Color(0xFF0E1422)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    alertGradient: LinearGradient(
      colors: [Color(0xFFDC2626), Color(0xFF991B1B)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  );

  static const AppThemePalette neonCyanPalette = AppThemePalette(
    preset: ThemePreset.neonCyan,
    bgDark: Color(0xFF050B14),
    bgCard: Color(0xFF0C192E),
    bgCardElevated: Color(0xFF132746),
    bgSurface: Color(0xFF081220),
    bgGlass: Color(0x990C192E),
    accent: Color(0xFF00F0FF),
    accentGlow: Color(0xFF38BDF8),
    accentSecondary: Color(0xFF6366F1),
    accentSecondaryGlow: Color(0xFF818CF8),
    successEmerald: Color(0xFF10B981),
    alertRed: Color(0xFFF43F5E),
    alertRedBg: Color(0xFF4C0519),
    primaryGradient: LinearGradient(
      colors: [Color(0xFF00F0FF), Color(0xFF0284C7)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFF38BDF8), Color(0xFF0284C7)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardGradient: LinearGradient(
      colors: [Color(0xFF10213D), Color(0xFF091426)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    alertGradient: LinearGradient(
      colors: [Color(0xFFE11D48), Color(0xFF881337)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  );

  static const AppThemePalette emeraldShieldPalette = AppThemePalette(
    preset: ThemePreset.emeraldShield,
    bgDark: Color(0xFF040E0B),
    bgCard: Color(0xFF0A1F19),
    bgCardElevated: Color(0xFF102E25),
    bgSurface: Color(0xFF061511),
    bgGlass: Color(0x990A1F19),
    accent: Color(0xFF10B981),
    accentGlow: Color(0xFF34D399),
    accentSecondary: Color(0xFF06B6D4),
    accentSecondaryGlow: Color(0xFF22D3EE),
    successEmerald: Color(0xFF10B981),
    alertRed: Color(0xFFEF4444),
    alertRedBg: Color(0xFF5B1111),
    primaryGradient: LinearGradient(
      colors: [Color(0xFF10B981), Color(0xFF059669)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFF34D399), Color(0xFF10B981)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardGradient: LinearGradient(
      colors: [Color(0xFF0D2820), Color(0xFF071813)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    alertGradient: LinearGradient(
      colors: [Color(0xFFDC2626), Color(0xFF991B1B)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  );

  static const AppThemePalette amethystVioletPalette = AppThemePalette(
    preset: ThemePreset.amethystViolet,
    bgDark: Color(0xFF090614),
    bgCard: Color(0xFF150F2C),
    bgCardElevated: Color(0xFF201642),
    bgSurface: Color(0xFF0E0A1E),
    bgGlass: Color(0x99150F2C),
    accent: Color(0xFFA855F7),
    accentGlow: Color(0xFFC084FC),
    accentSecondary: Color(0xFFEC4899),
    accentSecondaryGlow: Color(0xFFF472B6),
    successEmerald: Color(0xFF10B981),
    alertRed: Color(0xFFF43F5E),
    alertRedBg: Color(0xFF4C0519),
    primaryGradient: LinearGradient(
      colors: [Color(0xFFA855F7), Color(0xFF7C3AED)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    accentGradient: LinearGradient(
      colors: [Color(0xFFC084FC), Color(0xFFA855F7)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    cardGradient: LinearGradient(
      colors: [Color(0xFF1C133A), Color(0xFF110B24)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    alertGradient: LinearGradient(
      colors: [Color(0xFFE11D48), Color(0xFF881337)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
  );

  // Backward compatibility static aliases (points to tactical amber by default)
  static Color get bgDark => tacticalAmberPalette.bgDark;
  static Color get bgCard => tacticalAmberPalette.bgCard;
  static Color get bgCardElevated => tacticalAmberPalette.bgCardElevated;
  static Color get bgSurface => tacticalAmberPalette.bgSurface;
  static const Color amberAccent = Color(0xFFF59E0B);
  static const Color amberGlow = Color(0xFFFBBF24);
  static const Color cyanAccent = Color(0xFF38BDF8);
  static const Color cyanGlow = Color(0xFF0284C7);
  static const Color emeraldAccent = Color(0xFF10B981);
  static const Color roseAlert = Color(0xFFEF4444);
  static const Color roseAlertBg = Color(0xFF5B1111);
  static Color get borderSubtle => tacticalAmberPalette.borderSubtle;
  static Color get borderMedium => tacticalAmberPalette.borderMedium;
  static Color get borderGlowAmber => tacticalAmberPalette.borderGlow;
  static Color get borderGlowCyan => tacticalAmberPalette.borderGlowSecondary;
  static LinearGradient get amberGradient => tacticalAmberPalette.primaryGradient;
  static LinearGradient get cyanGradient => tacticalAmberPalette.accentGradient;
  static LinearGradient get darkCardGradient => tacticalAmberPalette.cardGradient;
  static LinearGradient get alertGradient => tacticalAmberPalette.alertGradient;

  static AppThemePalette getPalette(ThemePreset preset) {
    switch (preset) {
      case ThemePreset.neonCyan:
        return neonCyanPalette;
      case ThemePreset.emeraldShield:
        return emeraldShieldPalette;
      case ThemePreset.amethystViolet:
        return amethystVioletPalette;
      case ThemePreset.tacticalAmber:
        return tacticalAmberPalette;
    }
  }

  // --- THEMEDATA GENERATOR WITH GOOGLE FONTS ---
  static ThemeData createThemeData(ThemePreset preset) {
    final p = getPalette(preset);

    final textTheme = GoogleFonts.plusJakartaSansTextTheme(
      ThemeData(brightness: Brightness.dark).textTheme,
    ).copyWith(
      displayLarge: GoogleFonts.outfit(
        color: Colors.white,
        fontSize: 32,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.5,
      ),
      displayMedium: GoogleFonts.outfit(
        color: Colors.white,
        fontSize: 26,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
      ),
      headlineMedium: GoogleFonts.outfit(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
      ),
      titleLarge: GoogleFonts.outfit(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: GoogleFonts.plusJakartaSans(
        color: Colors.white,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: GoogleFonts.plusJakartaSans(
        color: Colors.white.withValues(alpha: 0.9),
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.5,
      ),
      bodyMedium: GoogleFonts.plusJakartaSans(
        color: Colors.white.withValues(alpha: 0.75),
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.4,
      ),
      labelLarge: GoogleFonts.outfit(
        color: Colors.white,
        fontSize: 14,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.5,
      ),
    );

    return ThemeData(
      brightness: Brightness.dark,
      primaryColor: p.accent,
      scaffoldBackgroundColor: p.bgDark,
      textTheme: textTheme,
      colorScheme: ColorScheme.dark(
        primary: p.accent,
        secondary: p.accentSecondary,
        surface: p.bgCard,
        error: p.alertRed,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.bgDark,
        elevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: GoogleFonts.outfit(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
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
        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.35), fontSize: 14),
        labelStyle: const TextStyle(color: Colors.white70, fontSize: 14),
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
          borderSide: BorderSide(color: p.accent, width: 1.8),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: Colors.black,
          textStyle: GoogleFonts.outfit(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            letterSpacing: 0.5,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 2,
        ),
      ),
      useMaterial3: true,
    );
  }

  static ThemeData get darkTheme => createThemeData(ThemePreset.tacticalAmber);

  // --- GLASSMORPHIC & GLOW UTILITIES ---
  static BoxDecoration glassBoxDecoration({
    required AppThemePalette palette,
    double borderRadius = 20,
    bool glow = false,
    Color? borderColor,
  }) {
    return BoxDecoration(
      color: palette.bgCard.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(
        color: borderColor ?? (glow ? palette.borderGlow : palette.borderSubtle),
        width: glow ? 1.5 : 1.0,
      ),
      boxShadow: glow ? palette.glowShadow : palette.subtleCardShadow,
    );
  }

  static BoxDecoration gradientCardDecoration({
    required AppThemePalette palette,
    double borderRadius = 20,
    bool glow = false,
  }) {
    return BoxDecoration(
      gradient: palette.cardGradient,
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(
        color: glow ? palette.borderGlow : palette.borderSubtle,
        width: glow ? 1.5 : 1.0,
      ),
      boxShadow: glow ? palette.glowShadow : palette.subtleCardShadow,
    );
  }

  static TextStyle monoStyle({
    Color? color,
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w600,
    double letterSpacing = 0.5,
  }) {
    return GoogleFonts.jetBrainsMono(
      color: color ?? Colors.white,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle titleStyle({
    Color? color,
    double fontSize = 20,
    FontWeight fontWeight = FontWeight.w800,
    double letterSpacing = 0.5,
  }) {
    return GoogleFonts.outfit(
      color: color ?? Colors.white,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
    );
  }
}

// --- CONTROLLER FOR RUNTIME THEME SWITCHING ---
class ThemeController extends ChangeNotifier {
  ThemePreset _currentPreset = ThemePreset.tacticalAmber;

  ThemePreset get currentPreset => _currentPreset;
  AppThemePalette get palette => AppTheme.getPalette(_currentPreset);
  ThemeData get themeData => AppTheme.createThemeData(_currentPreset);

  ThemeController() {
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final savedId = prefs.getString('theme_name');
    _currentPreset = ThemePresetExtension.fromId(savedId);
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
