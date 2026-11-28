import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Custom crisp SVG icons & illustrations for Vision Assist.
class AppSvgs {
  AppSvgs._();

  static String _hex(Color c) {
    final r = (c.r * 255).round().toRadixString(16).padLeft(2, '0');
    final g = (c.g * 255).round().toRadixString(16).padLeft(2, '0');
    final b = (c.b * 255).round().toRadixString(16).padLeft(2, '0');
    return '#$r$g$b';
  }

  /// Smart glasses with integrated camera lens & signal waves.
  static Widget smartGlassesHero({
    Color accent = const Color(0xFF2563EB),
    double size = 44,
  }) {
    final hex = _hex(accent);
    final svg = '''
<svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M24 14C27.5 10.5 36.5 10.5 40 14" stroke="$hex" stroke-width="2.5" stroke-linecap="round" opacity="0.45"/>
  <path d="M27.5 18.5C29.8 16.5 34.2 16.5 36.5 18.5" stroke="$hex" stroke-width="2.5" stroke-linecap="round" opacity="0.75"/>
  <rect x="6" y="25" width="22" height="16" rx="6" fill="$hex" fill-opacity="0.12" stroke="$hex" stroke-width="2.8"/>
  <rect x="36" y="25" width="22" height="16" rx="6" fill="$hex" fill-opacity="0.12" stroke="$hex" stroke-width="2.8"/>
  <path d="M28 31C30.5 29.5 33.5 29.5 36 31" stroke="$hex" stroke-width="2.8" stroke-linecap="round"/>
  <circle cx="17" cy="33" r="3.5" fill="$hex"/>
  <circle cx="47" cy="33" r="3.5" fill="$hex" fill-opacity="0.35"/>
  <circle cx="53" cy="29" r="2" fill="$hex"/>
</svg>
''';
    return SvgPicture.string(svg, width: size, height: size);
  }

  /// Caregiver / Parent & Child linked shield illustration.
  static Widget parentChildLink({
    Color accent = const Color(0xFF0F766E),
    double size = 44,
  }) {
    final hex = _hex(accent);
    final svg = '''
<svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg">
  <circle cx="18" cy="24" r="7" fill="$hex" fill-opacity="0.14" stroke="$hex" stroke-width="2.6"/>
  <path d="M8 46C8 39.5 12.5 35 18 35C23.5 35 28 39.5 28 46" stroke="$hex" stroke-width="2.6" stroke-linecap="round"/>
  <circle cx="46" cy="27" r="5.5" fill="$hex" fill-opacity="0.14" stroke="$hex" stroke-width="2.6"/>
  <path d="M38 46C38 40.8 41.6 37 46 37C50.4 37 54 40.8 54 46" stroke="$hex" stroke-width="2.6" stroke-linecap="round"/>
  <path d="M27 24H37" stroke="$hex" stroke-width="2.4" stroke-linecap="round" stroke-dasharray="3 3"/>
  <circle cx="32" cy="16" r="4" fill="$hex"/>
</svg>
''';
    return SvgPicture.string(svg, width: size, height: size);
  }

  /// Camera standby / waiting illustration for dark viewport.
  static Widget cameraStandby({double size = 54}) {
    const svg = '''
<svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M10 20V14C10 11.8 11.8 10 14 10H20" stroke="#64748B" stroke-width="2.4" stroke-linecap="round"/>
  <path d="M54 20V14C54 11.8 52.2 10 50 10H44" stroke="#64748B" stroke-width="2.4" stroke-linecap="round"/>
  <path d="M10 44V50C10 52.2 11.8 54 14 54H20" stroke="#64748B" stroke-width="2.4" stroke-linecap="round"/>
  <path d="M54 44V50C54 52.2 52.2 54 50 54H44" stroke="#64748B" stroke-width="2.4" stroke-linecap="round"/>
  <rect x="17" y="22" width="30" height="20" rx="5" stroke="#94A3B8" stroke-width="2.2"/>
  <circle cx="32" cy="32" r="5" stroke="#60A5FA" stroke-width="2.2"/>
  <circle cx="41" cy="27" r="1.5" fill="#94A3B8"/>
</svg>
''';
    return SvgPicture.string(svg, width: size, height: size);
  }

  /// Safe shield SVG for empty alert history.
  static Widget shieldSafe({
    Color accent = const Color(0xFF0F766E),
    double size = 40,
  }) {
    final hex = _hex(accent);
    final svg = '''
<svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg">
  <path d="M32 8L12 16V30C12 43.2 20.5 54.4 32 58C43.5 54.4 52 43.2 52 30V16L32 8Z" fill="$hex" fill-opacity="0.10" stroke="$hex" stroke-width="2.5" stroke-linejoin="round"/>
  <path d="M23 32L29 38L41 25" stroke="$hex" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
''';
    return SvgPicture.string(svg, width: size, height: size);
  }
}
