import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:camera/camera.dart';
import '../../providers/blind_user_provider.dart';
import 'iot_settings_dialog.dart';
import 'model_manager_dialog.dart';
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
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppTheme.amberAccent, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Blind Assistant",
          style: TextStyle(
            color: AppTheme.amberAccent,
            fontWeight: FontWeight.w900,
            fontSize: 18,
            letterSpacing: 0.5,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.download_for_offline_outlined, color: Colors.white70),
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
          IconButton(
            icon: const Icon(Icons.tune_rounded, color: Colors.white70),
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
                    // Sensor & Model Status Bar
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF111827),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: blindProvider.isMonitoringFall
                              ? AppTheme.emeraldAccent.withValues(alpha: 0.6)
                              : AppTheme.roseAlert.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: blindProvider.isMonitoringFall
                                  ? AppTheme.emeraldAccent
                                  : AppTheme.roseAlert,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              blindProvider.settings.useOnDeviceModel
                                  ? (blindProvider.isModelDownloaded
                                      ? "OFFLINE MOONDREAM (READY)"
                                      : "ON-DEVICE AI (ACTIVE)")
                                  : "SERVER CLOUD VISION",
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppTheme.cyanAccent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              "${blindProvider.liveAccelMagnitude.toStringAsFixed(2)} G",
                              style: const TextStyle(
                                color: AppTheme.cyanAccent,
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Family Parent-Child Pairing Code Strip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppTheme.amberAccent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppTheme.amberAccent.withValues(alpha: 0.5),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.family_restroom_rounded, color: AppTheme.amberAccent, size: 20),
                              const SizedBox(width: 8),
                              const Text(
                                "PAIR CODE: ",
                                style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                blindProvider.pairingCode,
                                style: const TextStyle(
                                  color: AppTheme.amberAccent,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2.5,
                                ),
                              ),
                            ],
                          ),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.amberAccent,
                              foregroundColor: const Color(0xFF0A0E17),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              elevation: 0,
                            ),
                            onPressed: () => blindProvider.speakPairingCode(),
                            icon: const Icon(Icons.volume_up_rounded, size: 16),
                            label: const Text(
                              "SPEAK CODE",
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Camera Viewport HUD Preview (Phone Camera or ESP32-CAM)
                    Expanded(
                      flex: 3,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(18),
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
                                        padding: const EdgeInsets.all(14),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.white.withValues(alpha: 0.05),
                                        ),
                                        child: const Icon(Icons.videocam_outlined, size: 42, color: Colors.white54),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        blindProvider.settings.esp32Url.isNotEmpty
                                            ? "Streaming from ESP32-CAM Goggles\n${blindProvider.settings.esp32Url}"
                                            : "Camera Ready • Tap anywhere to scan",
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.7),
                                          fontSize: 12,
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
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: AppTheme.amberAccent.withValues(alpha: 0.6),
                                      width: 1.2,
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.touch_app_rounded, color: AppTheme.amberAccent, size: 16),
                                      SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          "TAP SCREEN ANYWHERE TO ANALYZE",
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: AppTheme.amberAccent,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 11,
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
                                          width: 44,
                                          height: 44,
                                          child: CircularProgressIndicator(
                                            color: AppTheme.amberAccent,
                                            strokeWidth: 3.5,
                                          ),
                                        ),
                                        SizedBox(height: 14),
                                        Text(
                                          "Analyzing Scene Ahead...",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Spoken Guidance Result Banner
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: blindProvider.lastResult?.isHazard == true
                            ? AppTheme.roseAlertBg
                            : const Color(0xFF131D2E),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: blindProvider.lastResult?.isHazard == true
                              ? AppTheme.roseAlert
                              : AppTheme.amberAccent,
                          width: 1.8,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(5),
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
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  blindProvider.lastResult?.isHazard == true
                                      ? "⚠️ HAZARD DETECTED"
                                      : "AUDIO NARRATION",
                                  style: TextStyle(
                                    color: blindProvider.lastResult?.isHazard == true
                                        ? AppTheme.roseAlert
                                        : AppTheme.amberAccent,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                    letterSpacing: 0.8,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            blindProvider.currentStatusMessage,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Accessible Big Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 54,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.amberAccent,
                                foregroundColor: const Color(0xFF0A0E17),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                elevation: 3,
                              ),
                              onPressed: () => blindProvider.analyzeAhead(promptType: "navigation"),
                              icon: const Icon(Icons.remove_red_eye_rounded, size: 24),
                              label: const Text(
                                "DESCRIBE AHEAD",
                                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 0.5),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 54,
                          width: 58,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.roseAlert,
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              elevation: 3,
                            ),
                            onPressed: () => blindProvider.analyzeAhead(promptType: "hazard_check"),
                            child: const Icon(Icons.stairs_rounded, size: 26),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    // Continuous Narration & Manual Fall Test Row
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
                              ),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            onPressed: () => blindProvider.toggleAutoNarration(),
                            icon: Icon(
                              blindProvider.settings.autoNarration ? Icons.sync_rounded : Icons.sync_disabled_rounded,
                              color: blindProvider.settings.autoNarration ? AppTheme.emeraldAccent : Colors.white60,
                              size: 16,
                            ),
                            label: Text(
                              blindProvider.settings.autoNarration ? "AUTO-VOICE ON" : "AUTO-VOICE OFF",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: blindProvider.settings.autoNarration ? AppTheme.emeraldAccent : Colors.white70,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white70,
                              side: const BorderSide(color: Colors.white24),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            onPressed: () => blindProvider.simulateTestFall(),
                            icon: const Icon(Icons.play_circle_outline_rounded, size: 16, color: AppTheme.roseAlert),
                            label: const Text(
                              "TEST FALL ALERT",
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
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
      width: 20,
      height: 20,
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
      color: Colors.red.shade900.withValues(alpha: 0.96),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.warning_amber_rounded, size: 72, color: Colors.white),
              const SizedBox(height: 12),
              const Text(
                "🚨 FALL DETECTED! 🚨",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                "Are you okay? If you do not cancel, an emergency alert with recent photos and GPS coordinates will be sent to your Caretaker.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: Colors.white, height: 1.4),
              ),
              const SizedBox(height: 28),

              // Countdown Number
              Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.4),
                  border: Border.all(color: Colors.white, width: 4),
                ),
                child: Center(
                  child: Text(
                    "${provider.countdownSecondsRemaining}",
                    style: const TextStyle(
                      fontSize: 54,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.amberAccent,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // Giant "I AM OK" button
              SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 6,
                  ),
                  onPressed: () => provider.cancelFallCountdown(),
                  child: const Text(
                    "✋ I AM OK (CANCEL ALERT)",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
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
