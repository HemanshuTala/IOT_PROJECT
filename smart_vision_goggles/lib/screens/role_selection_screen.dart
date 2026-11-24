import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/blind_user_provider.dart';
import '../providers/caretaker_provider.dart';
import 'blind_person/blind_home_screen.dart';
import 'caretaker/caretaker_dashboard_screen.dart';
import 'blind_person/iot_settings_dialog.dart';

class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          "ThirdEye • Assistive Vision",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings, color: Colors.white70),
            onPressed: () {
              final blindProvider = Provider.of<BlindUserProvider>(context, listen: false);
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
          )
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              const Center(
                child: Text(
                  "Smart IoT Vision & Caretaker System",
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF38BDF8),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Center(
                child: Text(
                  "AI-Powered Vision Goggles (Moondream VLM) with Gyro Fall Detection & Caretaker Alerts",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: Colors.white60),
                ),
              ),
              const SizedBox(height: 36),

              // Card 1: Blind Person App Mode
              Expanded(
                child: _buildRoleCard(
                  context: context,
                  title: "👓 BLIND PERSON MODE",
                  subtitle: "Smart Goggles • Voice Audio Guide",
                  description:
                      "• High-contrast accessible interface\n• Real-time Moondream Vision Audio ('Ahead there is...')\n• Gyroscope & Accelerometer Fall Detection\n• 10s voice cancel & auto emergency dispatch",
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  buttonText: "ENTER AS BLIND USER",
                  buttonColor: Colors.black87,
                  textColor: Colors.black,
                  onTap: () {
                    final blindProvider = Provider.of<BlindUserProvider>(context, listen: false);
                    blindProvider.init();
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const BlindHomeScreen()),
                    );
                  },
                ),
              ),

              const SizedBox(height: 20),

              // Card 2: Caretaker App Mode
              Expanded(
                child: _buildRoleCard(
                  context: context,
                  title: "🛡️ CARETAKER / PARENT MODE",
                  subtitle: "Emergency Monitor • Live Snapshots",
                  description:
                      "• Real-time Urgent Fall Alerts with Sound\n• Camera snapshots taken at the moment of fall\n• Live GPS Map Location tracking\n• One-tap Emergency Call & SMS triggers",
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  buttonText: "ENTER AS CARETAKER",
                  buttonColor: Colors.white,
                  textColor: Colors.white,
                  onTap: () {
                    final caretakerProvider = Provider.of<CaretakerProvider>(context, listen: false);
                    caretakerProvider.init();
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CaretakerDashboardScreen()),
                    );
                  },
                ),
              ),

              const SizedBox(height: 16),
              const Center(
                child: Text(
                  "Backend: Node.js Express + MongoDB Atlas",
                  style: TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoleCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required String description,
    required LinearGradient gradient,
    required String buttonText,
    required Color buttonColor,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: gradient.colors.first.withOpacity(0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          )
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: textColor,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: textColor.withOpacity(0.85),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Text(
              description,
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: textColor.withOpacity(0.9),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: buttonColor,
                foregroundColor: buttonColor == Colors.white ? const Color(0xFF1E3A8A) : Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 4,
              ),
              onPressed: onTap,
              child: Text(
                buttonText,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
              ),
            ),
          )
        ],
      ),
    );
  }
}
