import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/blind_user_provider.dart';
import '../providers/caretaker_provider.dart';
import 'blind_person/blind_home_screen.dart';
import 'caretaker/caretaker_dashboard_screen.dart';
import 'blind_person/iot_settings_dialog.dart';
import '../utils/app_theme.dart';

class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final blindProvider = Provider.of<BlindUserProvider>(context);

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0F172A),
              Color(0xFF080D1A),
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              children: [
                // Top Bar with branding & settings
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // System Status Chip
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppTheme.bgCard,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppTheme.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppTheme.emeraldAccent,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.emeraldAccent,
                                    blurRadius: 6,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              "SYSTEM READY",
                              style: TextStyle(
                                color: AppTheme.emeraldAccent,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Quick Settings Button
                      IconButton(
                        style: IconButton.styleFrom(
                          backgroundColor: AppTheme.bgCard,
                          padding: const EdgeInsets.all(10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(color: AppTheme.borderSubtle),
                          ),
                        ),
                        icon: const Icon(Icons.settings_outlined, color: Colors.white, size: 20),
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (_) => IotSettingsDialog(
                              settings: blindProvider.settings,
                              onSaved: (s) {
                                blindProvider.updateSettings(s);
                              },
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                // Hero Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [AppTheme.amberAccent, AppTheme.cyanAccent],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.cyanAccent.withValues(alpha: 0.3),
                              blurRadius: 20,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.visibility_rounded,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        "THIRDEYE AI",
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2.0,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Next-Gen Assistive Vision & Fall Guardian",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withValues(alpha: 0.65),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Role Cards
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0),
                  child: Column(
                    children: [
                      // Role 1: Blind User
                      _buildRoleCard(
                        context: context,
                        badge: "ACCESSIBILITY • HIGH CONTRAST",
                        badgeColor: AppTheme.amberAccent,
                        icon: Icons.remove_red_eye_rounded,
                        title: "Blind User Assistant",
                        subtitle: "Smart Vision Goggles & Voice Audio Guide",
                        features: [
                          "Moondream Scene Narration",
                          "Hazard & Obstacle Warning",
                          "Gyro & Impact Fall Detection",
                          "10s Voice / Haptic Cancel SOS",
                        ],
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2B1F05), Color(0xFF17130A)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderColor: AppTheme.amberAccent.withValues(alpha: 0.7),
                        glowColor: AppTheme.amberAccent.withValues(alpha: 0.2),
                        buttonText: "ENTER BLIND USER MODE",
                        buttonColor: AppTheme.amberAccent,
                        buttonTextColor: const Color(0xFF0A0E17),
                        onTap: () {
                          blindProvider.init();
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const BlindHomeScreen()),
                          );
                        },
                      ),

                      const SizedBox(height: 16),

                      // Role 2: Caretaker
                      _buildRoleCard(
                        context: context,
                        badge: "MONITORING • GUARDIAN",
                        badgeColor: AppTheme.cyanAccent,
                        icon: Icons.shield_rounded,
                        title: "Caretaker Guardian",
                        subtitle: "Real-time Telemetry & Live Emergency Alerts",
                        features: [
                          "Instant Push Fall Notifications",
                          "Impact Scene Camera Snapshots",
                          "Live GPS Location & Maps",
                          "1-Tap Emergency Phone & SMS",
                        ],
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0C243B), Color(0xFF091426)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderColor: AppTheme.cyanAccent.withValues(alpha: 0.7),
                        glowColor: AppTheme.cyanAccent.withValues(alpha: 0.2),
                        buttonText: "ENTER CARETAKER PORTAL",
                        buttonColor: AppTheme.cyanAccent,
                        buttonTextColor: const Color(0xFF0A0E17),
                        onTap: () {
                          final caretakerProvider = Provider.of<CaretakerProvider>(context, listen: false);
                          caretakerProvider.init();
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const CaretakerDashboardScreen()),
                          );
                        },
                      ),

                      const SizedBox(height: 18),

                      // Footer Hardware Status
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.hub_rounded, size: 14, color: Colors.white.withValues(alpha: 0.4)),
                            const SizedBox(width: 6),
                            Text(
                              "Moondream AI • ESP32-CAM IoT • Node.js Backend",
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.4),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoleCard({
    required BuildContext context,
    required String badge,
    required Color badgeColor,
    required IconData icon,
    required String title,
    required String subtitle,
    required List<String> features,
    required LinearGradient gradient,
    required Color borderColor,
    required Color glowColor,
    required String buttonText,
    required Color buttonColor,
    required Color buttonTextColor,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: glowColor,
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: Badge and Icon
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.5)),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: badgeColor, size: 20),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Title & Subtitle
          Text(
            title,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.white.withValues(alpha: 0.7),
            ),
          ),

          const SizedBox(height: 12),

          // Feature Grid / Chips
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: features.map((feature) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle_rounded, size: 12, color: badgeColor),
                    const SizedBox(width: 5),
                    Text(
                      feature,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.white.withValues(alpha: 0.85),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 16),

          // Primary Button
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: buttonColor,
                foregroundColor: buttonTextColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 4,
                shadowColor: buttonColor.withValues(alpha: 0.5),
              ),
              onPressed: onTap,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    buttonText,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_rounded, size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
