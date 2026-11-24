import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/blind_user_provider.dart';
import '../providers/caretaker_provider.dart';
import 'blind_person/blind_home_screen.dart';
import 'caretaker/caretaker_dashboard_screen.dart';
import 'blind_person/iot_settings_dialog.dart';
import 'blind_person/model_manager_dialog.dart';
import 'common/theme_selector_sheet.dart';
import 'auth/auth_screen.dart';

class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final blindProvider = Provider.of<BlindUserProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFF090D16),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Bar: Status + Theme + Auth + Settings
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131B2E),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.circle, color: Color(0xFF10B981), size: 8),
                        SizedBox(width: 5),
                        Text(
                          "READY",
                          style: TextStyle(
                            color: Color(0xFF10B981),
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Theme Switcher Button
                      IconButton(
                        tooltip: "Switch Theme Preset",
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFF131B2E),
                          padding: const EdgeInsets.all(6),
                          minimumSize: const Size(34, 34),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(color: Colors.white12),
                          ),
                        ),
                        icon: const Icon(Icons.palette_outlined, color: Color(0xFFF59E0B), size: 17),
                        onPressed: () => ThemeSelectorSheet.show(context),
                      ),
                      const SizedBox(width: 4),
                      // Account / Auth Button
                      IconButton(
                        tooltip: "Account & Pairing",
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFF131B2E),
                          padding: const EdgeInsets.all(6),
                          minimumSize: const Size(34, 34),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(color: Colors.white12),
                          ),
                        ),
                        icon: const Icon(Icons.person_outline_rounded, color: Color(0xFF38BDF8), size: 17),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AuthScreen(
                                backendUrl: blindProvider.settings.backendUrl,
                                onAuthSuccess: () {
                                  Navigator.pop(context);
                                },
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      // IoT Settings Button
                      IconButton(
                        tooltip: "IoT & Server Settings",
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFF131B2E),
                          padding: const EdgeInsets.all(6),
                          minimumSize: const Size(34, 34),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(color: Colors.white12),
                          ),
                        ),
                        icon: const Icon(Icons.settings_outlined, color: Colors.white70, size: 17),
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
                      const SizedBox(width: 4),
                      // Model Offline Manager Button
                      IconButton(
                        tooltip: "Vision AI Mode",
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFF0369A1).withValues(alpha: 0.3),
                          padding: const EdgeInsets.all(6),
                          minimumSize: const Size(34, 34),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(
                              color: Color(0xFF38BDF8),
                              width: 1.2,
                            ),
                          ),
                        ),
                        icon: const Icon(
                          Icons.bolt_rounded,
                          color: Color(0xFF38BDF8),
                          size: 18,
                        ),
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (_) => ModelManagerDialog(
                              settings: blindProvider.settings,
                              onModelStatusChanged: () => blindProvider.refreshModelStatus(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Brand Emblem & Title
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFFF59E0B), Color(0xFF06B6D4)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF06B6D4).withValues(alpha: 0.35),
                            blurRadius: 18,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Icon(Icons.visibility_rounded, color: Colors.white, size: 30),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      "THIRDEYE AI",
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2.5,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      "Smart Assistive Vision & Fall Guardian",
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white60,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Vision AI Mode Banner
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (_) => ModelManagerDialog(
                        settings: blindProvider.settings,
                        onModelStatusChanged: () => blindProvider.refreshModelStatus(),
                      ),
                    );
                  },
                  child: Builder(
                    builder: (context) {
                      final isWsActive = !blindProvider.isModelDownloaded ||
                          (!blindProvider.settings.useOnDeviceModel && blindProvider.settings.useWebSocket);

                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isWsActive
                                ? [const Color(0xFF0369A1), const Color(0xFF0284C7)]
                                : (blindProvider.isModelDownloaded
                                    ? [const Color(0xFF065F46), const Color(0xFF047857)]
                                    : [const Color(0xFF9A3412), const Color(0xFFD97706)]),
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isWsActive
                                ? const Color(0xFF38BDF8)
                                : (blindProvider.isModelDownloaded ? const Color(0xFF34D399) : const Color(0xFFFDE68A)),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: (isWsActive
                                      ? Colors.lightBlue
                                      : (blindProvider.isModelDownloaded ? Colors.green : Colors.amber))
                                  .withValues(alpha: 0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.black.withValues(alpha: 0.25),
                              ),
                              child: Icon(
                                isWsActive
                                    ? Icons.bolt_rounded
                                    : (blindProvider.isModelDownloaded
                                        ? Icons.check_circle_rounded
                                        : Icons.cloud_download_rounded),
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isWsActive
                                        ? "⚡ REAL-TIME WEBSOCKET AI (0 MB)"
                                        : (blindProvider.isModelDownloaded
                                            ? "MOONDREAM AI: READY (${blindProvider.downloadedModelSizeMb.toStringAsFixed(1)} MB)"
                                            : "DOWNLOAD MOONDREAM AI (OFFLINE)"),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isWsActive
                                        ? "Instant guidance via WebSocket • 0 MB download on phone"
                                        : (blindProvider.isModelDownloaded
                                            ? "On-device weights loaded. Tap to manage."
                                            : "Tap here to download Hugging Face model weights."),
                                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 14),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Role Card 1: Blind Person Mode
              _buildRoleCard(
                accentColor: const Color(0xFFF59E0B),
                badgeText: "VOICE • HIGH CONTRAST",
                icon: Icons.remove_red_eye_rounded,
                title: "Blind Person Mode",
                subtitle: "Spoken scene guidance, obstacle alerts, and automatic fall emergency protection.",
                buttonText: "START VISION GUIDANCE",
                buttonBgColor: const Color(0xFFF59E0B),
                buttonTextColor: Colors.black,
                onTap: () {
                  blindProvider.init();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const BlindHomeScreen()),
                  );
                },
              ),

              const SizedBox(height: 14),

              // Role Card 2: Caretaker Dashboard
              _buildRoleCard(
                accentColor: const Color(0xFF38BDF8),
                badgeText: "GUARDIAN • REAL-TIME",
                icon: Icons.shield_rounded,
                title: "Caretaker Dashboard",
                subtitle: "Live telemetry, accident snapshots, GPS maps, and 1-tap emergency calling.",
                buttonText: "OPEN GUARDIAN PORTAL",
                buttonBgColor: const Color(0xFF38BDF8),
                buttonTextColor: Colors.black,
                onTap: () {
                  final caretakerProvider = Provider.of<CaretakerProvider>(context, listen: false);
                  caretakerProvider.init();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CaretakerDashboardScreen()),
                  );
                },
              ),

              const SizedBox(height: 24),

              // Bottom subtle footer
              const Center(
                child: Text(
                  "Moondream AI • ESP32-CAM • Node.js Express",
                  style: TextStyle(
                    color: Colors.white30,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoleCard({
    required Color accentColor,
    required String badgeText,
    required IconData icon,
    required String title,
    required String subtitle,
    required String buttonText,
    required Color buttonBgColor,
    required Color buttonTextColor,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF131B2E),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accentColor.withValues(alpha: 0.4), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: accentColor, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      badgeText,
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.white70,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: buttonBgColor,
                foregroundColor: buttonTextColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 2,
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
                  const SizedBox(width: 6),
                  const Icon(Icons.arrow_forward_rounded, size: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
