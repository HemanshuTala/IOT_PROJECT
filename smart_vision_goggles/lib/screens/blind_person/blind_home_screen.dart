import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:camera/camera.dart';
import '../../providers/blind_user_provider.dart';
import 'iot_settings_dialog.dart';

class BlindHomeScreen extends StatelessWidget {
  const BlindHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final blindProvider = Provider.of<BlindUserProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFF000000), // Pure Black for maximum contrast
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        elevation: 2,
        title: const Text(
          "GOGGLES • BLIND MODE",
          style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFFBBF24), fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings, color: Colors.white, size: 28),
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
          )
        ],
      ),
      body: Stack(
        children: [
          // Main Body: Tap anywhere to inspect ahead
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (!blindProvider.isFallCountdownActive && !blindProvider.isAnalyzing) {
                blindProvider.analyzeAhead(promptType: "navigation");
              }
            },
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Sensor Status & Live G-Force
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: blindProvider.isMonitoringFall ? Colors.greenAccent : Colors.redAccent,
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.sensors,
                                color: blindProvider.isMonitoringFall ? Colors.greenAccent : Colors.redAccent,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                blindProvider.settings.useOnDeviceModel
                                    ? "AI: ON-DEVICE (100% LOCAL)"
                                    : "AI: SERVER MODE",
                                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          Text(
                            "${blindProvider.liveAccelMagnitude.toStringAsFixed(2)}G",
                            style: const TextStyle(
                              color: Color(0xFF38BDF8),
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          )
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Camera Viewport Preview (Phone Camera or ESP32-CAM)
                    Expanded(
                      flex: 3,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          color: const Color(0xFF111827),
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
                                      const Icon(Icons.videocam_outlined, size: 64, color: Colors.white38),
                                      const SizedBox(height: 8),
                                      Text(
                                        blindProvider.settings.esp32Url.isNotEmpty
                                            ? "Streaming from ESP32-CAM Goggles\n${blindProvider.settings.esp32Url}"
                                            : "Camera Ready",
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(color: Colors.white60, fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),

                              // Overlay instruction
                              Positioned(
                                bottom: 12,
                                left: 12,
                                right: 12,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withOpacity(0.75),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    "👉 TAP SCREEN ANYWHERE TO ANALYZE AHEAD",
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Color(0xFFFBBF24),
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),

                              if (blindProvider.isAnalyzing)
                                Container(
                                  color: Colors.black54,
                                  child: const Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        CircularProgressIndicator(color: Color(0xFFFBBF24)),
                                        SizedBox(height: 12),
                                        Text(
                                          "Moondream AI Analyzing...",
                                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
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
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: blindProvider.lastResult?.isHazard == true
                            ? const Color(0xFF7F1D1D)
                            : const Color(0xFF1E293B),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: blindProvider.lastResult?.isHazard == true
                              ? Colors.redAccent
                              : const Color(0xFFFBBF24),
                          width: 2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                blindProvider.lastResult?.isHazard == true
                                    ? Icons.warning_amber_rounded
                                    : Icons.volume_up_rounded,
                                color: blindProvider.lastResult?.isHazard == true
                                    ? Colors.redAccent
                                    : const Color(0xFFFBBF24),
                                size: 24,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                blindProvider.lastResult?.isHazard == true
                                    ? "HAZARD DETECTED"
                                    : "AUDIO NARRATION",
                                style: TextStyle(
                                  color: blindProvider.lastResult?.isHazard == true
                                      ? Colors.redAccent
                                      : const Color(0xFFFBBF24),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            blindProvider.currentStatusMessage,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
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
                                backgroundColor: const Color(0xFFFBBF24),
                                foregroundColor: Colors.black,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                elevation: 4,
                              ),
                              onPressed: () => blindProvider.analyzeAhead(promptType: "navigation"),
                              icon: const Icon(Icons.remove_red_eye, size: 28),
                              label: const Text(
                                "DESCRIBE AHEAD",
                                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 60,
                          width: 60,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFDC2626),
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () => blindProvider.analyzeAhead(promptType: "hazard_check"),
                            child: const Icon(Icons.stairs, size: 30),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Continuous Speech & Test Simulation
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: blindProvider.settings.autoNarration
                                    ? Colors.greenAccent
                                    : Colors.white30,
                              ),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () => blindProvider.toggleAutoNarration(),
                            icon: Icon(
                              blindProvider.settings.autoNarration ? Icons.sync : Icons.sync_disabled,
                              color: blindProvider.settings.autoNarration ? Colors.greenAccent : Colors.white70,
                              size: 18,
                            ),
                            label: Text(
                              blindProvider.settings.autoNarration ? "AUTO-VOICE: ON" : "AUTO-VOICE: OFF",
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white70,
                              side: const BorderSide(color: Colors.white24),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () => blindProvider.simulateTestFall(),
                            icon: const Icon(Icons.play_circle_outline, size: 18, color: Color(0xFFF87171)),
                            label: const Text("TEST FALL ALERT", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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

  Widget _buildFallCountdownOverlay(BuildContext context, BlindUserProvider provider) {
    return Container(
      color: Colors.red.shade900.withOpacity(0.96),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.warning_amber_rounded, size: 80, color: Colors.white),
              const SizedBox(height: 12),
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
              const Text(
                "Are you okay? If you do not cancel, an emergency alert with recent photos and GPS coordinates will be sent to your Caretaker.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.white, height: 1.4),
              ),
              const SizedBox(height: 32),

              // Countdown Number
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withOpacity(0.4),
                  border: Border.all(color: Colors.white, width: 4),
                ),
                child: Center(
                  child: Text(
                    "${provider.countdownSecondsRemaining}",
                    style: const TextStyle(
                      fontSize: 60,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFFBBF24),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 36),

              // Giant "I AM OK" button
              SizedBox(
                width: double.infinity,
                height: 70,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 8,
                  ),
                  onPressed: () => provider.cancelFallCountdown(),
                  child: const Text(
                    "✋ I AM OK (CANCEL ALERT)",
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.1,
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
