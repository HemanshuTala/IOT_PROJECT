import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:camera/camera.dart';
import '../../providers/blind_user_provider.dart';
import 'iot_settings_dialog.dart';
import '../../utils/app_theme.dart';

class BlindHomeScreen extends StatelessWidget {
  const BlindHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final blindProvider = Provider.of<BlindUserProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFF000000), // Pure Black for maximum contrast & OLED power saving
      appBar: AppBar(
        backgroundColor: const Color(0xFF0D121F),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppTheme.amberAccent, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.amberAccent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.remove_red_eye_rounded, color: AppTheme.amberAccent, size: 20),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "BLIND ASSISTANT",
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppTheme.amberAccent,
                    fontSize: 16,
                    letterSpacing: 1.0,
                  ),
                ),
                Text(
                  "AI Audio Guidance & Fall Guard",
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.tune_rounded, color: Colors.white, size: 20),
            ),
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
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          // Main Body: Tap anywhere on screen to trigger analysis
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (!blindProvider.isFallCountdownActive && !blindProvider.isAnalyzing) {
                blindProvider.analyzeAhead(promptType: "navigation");
              }
            },
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Sensor Status & Live G-Force Strip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(
                        color: const Color(0xFF111827),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: blindProvider.isMonitoringFall
                              ? AppTheme.emeraldAccent.withValues(alpha: 0.6)
                              : AppTheme.roseAlert.withValues(alpha: 0.6),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: blindProvider.isMonitoringFall
                                      ? AppTheme.emeraldAccent
                                      : AppTheme.roseAlert,
                                  boxShadow: [
                                    BoxShadow(
                                      color: blindProvider.isMonitoringFall
                                          ? AppTheme.emeraldAccent.withValues(alpha: 0.6)
                                          : AppTheme.roseAlert.withValues(alpha: 0.6),
                                      blurRadius: 6,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                blindProvider.settings.useOnDeviceModel
                                    ? "ON-DEVICE NPU"
                                    : "SERVER CLOUD VLM",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppTheme.cyanAccent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.speed_rounded, size: 14, color: AppTheme.cyanAccent),
                                const SizedBox(width: 4),
                                Text(
                                  "${blindProvider.liveAccelMagnitude.toStringAsFixed(2)} G",
                                  style: const TextStyle(
                                    color: AppTheme.cyanAccent,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          )
                        ],
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Camera Viewport HUD Preview (Phone Camera or ESP32-CAM)
                    Expanded(
                      flex: 3,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppTheme.amberAccent.withValues(alpha: 0.3),
                              width: 1.5,
                            ),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (blindProvider.isCameraInitialized && blindProvider.cameraController != null)
                                CameraPreview(blindProvider.cameraController!)
                              else
                                Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(16),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.white.withValues(alpha: 0.05),
                                        ),
                                        child: const Icon(Icons.videocam_outlined, size: 48, color: Colors.white54),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        blindProvider.settings.esp32Url.isNotEmpty
                                            ? "Streaming from ESP32-CAM Goggles\n${blindProvider.settings.esp32Url}"
                                            : "Camera Ready • Tap to Scan",
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.7),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                              // Viewfinder HUD Corner brackets
                              Positioned(
                                top: 12,
                                left: 12,
                                child: _buildHudBracket(isTop: true, isLeft: true),
                              ),
                              Positioned(
                                top: 12,
                                right: 12,
                                child: _buildHudBracket(isTop: true, isLeft: false),
                              ),
                              Positioned(
                                bottom: 60,
                                left: 12,
                                child: _buildHudBracket(isTop: false, isLeft: true),
                              ),
                              Positioned(
                                bottom: 60,
                                right: 12,
                                child: _buildHudBracket(isTop: false, isLeft: false),
                              ),

                              // Overlay instruction pill
                              Positioned(
                                bottom: 12,
                                left: 16,
                                right: 16,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppTheme.amberAccent.withValues(alpha: 0.6),
                                      width: 1.2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.5),
                                        blurRadius: 10,
                                      ),
                                    ],
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.touch_app_rounded, color: AppTheme.amberAccent, size: 18),
                                      SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          "TAP SCREEN ANYWHERE TO ANALYZE",
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: AppTheme.amberAccent,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 12,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // Scanning Animation Overlay
                              if (blindProvider.isAnalyzing)
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.75),
                                  ),
                                  child: const Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          width: 48,
                                          height: 48,
                                          child: CircularProgressIndicator(
                                            color: AppTheme.amberAccent,
                                            strokeWidth: 3.5,
                                          ),
                                        ),
                                        SizedBox(height: 16),
                                        Text(
                                          "Moondream AI Analyzing Scene...",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                        SizedBox(height: 4),
                                        Text(
                                          "Generating audio guidance",
                                          style: TextStyle(color: Colors.white60, fontSize: 12),
                                        )
                                      ],
                                    ),
                                  ),
                                )
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Spoken Guidance Result Banner
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: blindProvider.lastResult?.isHazard == true
                            ? AppTheme.roseAlertBg
                            : const Color(0xFF131D2E),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: blindProvider.lastResult?.isHazard == true
                              ? AppTheme.roseAlert
                              : AppTheme.amberAccent,
                          width: 2.0,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: blindProvider.lastResult?.isHazard == true
                                ? AppTheme.roseAlert.withValues(alpha: 0.3)
                                : AppTheme.amberAccent.withValues(alpha: 0.15),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          )
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: blindProvider.lastResult?.isHazard == true
                                      ? AppTheme.roseAlert.withValues(alpha: 0.2)
                                      : AppTheme.amberAccent.withValues(alpha: 0.2),
                                ),
                                child: Icon(
                                  blindProvider.lastResult?.isHazard == true
                                      ? Icons.warning_rounded
                                      : Icons.volume_up_rounded,
                                  color: blindProvider.lastResult?.isHazard == true
                                      ? AppTheme.roseAlert
                                      : AppTheme.amberAccent,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                blindProvider.lastResult?.isHazard == true
                                    ? "⚠️ HAZARD DETECTED"
                                    : "AUDIO NARRATION",
                                style: TextStyle(
                                  color: blindProvider.lastResult?.isHazard == true
                                      ? AppTheme.roseAlert
                                      : AppTheme.amberAccent,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            blindProvider.currentStatusMessage,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Accessible Big Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 60,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.amberAccent,
                                foregroundColor: const Color(0xFF0A0E17),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                elevation: 4,
                                shadowColor: AppTheme.amberAccent.withValues(alpha: 0.4),
                              ),
                              onPressed: () => blindProvider.analyzeAhead(promptType: "navigation"),
                              icon: const Icon(Icons.remove_red_eye_rounded, size: 28),
                              label: const Text(
                                "DESCRIBE AHEAD",
                                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 0.5),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          height: 60,
                          width: 64,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.roseAlert,
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              elevation: 4,
                              shadowColor: AppTheme.roseAlert.withValues(alpha: 0.4),
                            ),
                            onPressed: () => blindProvider.analyzeAhead(promptType: "hazard_check"),
                            child: const Icon(Icons.stairs_rounded, size: 30),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Auto-voice toggle & Test simulation buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: blindProvider.settings.autoNarration
                                    ? AppTheme.emeraldAccent
                                    : Colors.white24,
                                width: 1.5,
                              ),
                              backgroundColor: blindProvider.settings.autoNarration
                                  ? AppTheme.emeraldAccent.withValues(alpha: 0.12)
                                  : Colors.transparent,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () => blindProvider.toggleAutoNarration(),
                            icon: Icon(
                              blindProvider.settings.autoNarration ? Icons.sync_rounded : Icons.sync_disabled_rounded,
                              color: blindProvider.settings.autoNarration ? AppTheme.emeraldAccent : Colors.white60,
                              size: 18,
                            ),
                            label: Text(
                              blindProvider.settings.autoNarration ? "AUTO-VOICE: ACTIVE" : "AUTO-VOICE: OFF",
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: blindProvider.settings.autoNarration ? AppTheme.emeraldAccent : Colors.white70,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white70,
                              side: BorderSide(color: AppTheme.roseAlert.withValues(alpha: 0.5)),
                              backgroundColor: AppTheme.roseAlert.withValues(alpha: 0.08),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () => blindProvider.simulateTestFall(),
                            icon: const Icon(Icons.play_circle_outline_rounded, size: 18, color: AppTheme.roseAlert),
                            label: const Text(
                              "TEST FALL ALERT",
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppTheme.roseAlert),
                            ),
                          ),
                        ),
                      ],
                    )
                  ],
                ),
              ),
            ),
          ),

          // EMERGENCY FULLSCREEN COUNTDOWN OVERLAY
          if (blindProvider.isFallCountdownActive)
            _buildFallCountdownOverlay(context, blindProvider),
        ],
      ),
    );
  }

  Widget _buildHudBracket({required bool isTop, required bool isLeft}) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        border: Border(
          top: isTop ? const BorderSide(color: AppTheme.amberAccent, width: 2.5) : BorderSide.none,
          bottom: !isTop ? const BorderSide(color: AppTheme.amberAccent, width: 2.5) : BorderSide.none,
          left: isLeft ? const BorderSide(color: AppTheme.amberAccent, width: 2.5) : BorderSide.none,
          right: !isLeft ? const BorderSide(color: AppTheme.amberAccent, width: 2.5) : BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildFallCountdownOverlay(BuildContext context, BlindUserProvider provider) {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.center,
          radius: 0.9,
          colors: [
            Color(0xFF991B1B),
            Color(0xFF450A0A),
          ],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.15),
                ),
                child: const Icon(Icons.warning_amber_rounded, size: 70, color: Colors.white),
              ),
              const SizedBox(height: 16),
              const Text(
                "🚨 FALL DETECTED! 🚨",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                "Are you okay? If you don't cancel, an emergency alert with camera snapshots & GPS coordinates will be sent to your Caretaker.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.white.withValues(alpha: 0.9),
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 28),

              // Countdown Number Ring
              Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.5),
                  border: Border.all(color: AppTheme.amberAccent, width: 5),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.amberAccent.withValues(alpha: 0.4),
                      blurRadius: 24,
                      spreadRadius: 4,
                    )
                  ],
                ),
                child: Center(
                  child: Text(
                    "${provider.countdownSecondsRemaining}",
                    style: const TextStyle(
                      fontSize: 64,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.amberAccent,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 36),

              // Giant "I AM OK" button
              SizedBox(
                width: double.infinity,
                height: 72,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF0F172A),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    elevation: 8,
                    shadowColor: Colors.black.withValues(alpha: 0.6),
                  ),
                  onPressed: () => provider.cancelFallCountdown(),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.front_hand_rounded, size: 28),
                      SizedBox(width: 10),
                      Text(
                        "I AM OK (CANCEL SOS)",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
