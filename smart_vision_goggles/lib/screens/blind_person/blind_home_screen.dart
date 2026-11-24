import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:camera/camera.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import '../../providers/blind_user_provider.dart';
import '../../services/iot_sensor_service.dart';
import 'iot_settings_dialog.dart';
import 'model_manager_dialog.dart';
import '../common/theme_selector_sheet.dart';
import '../../utils/app_theme.dart';

class BlindHomeScreen extends StatelessWidget {
  const BlindHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final blindProvider = Provider.of<BlindUserProvider>(context);
    final themeController = Provider.of<ThemeController>(context);
    final palette = themeController.palette;

    return Scaffold(
      backgroundColor: Colors.black, // Pure black for OLED power saving & maximum accessibility contrast
      appBar: AppBar(
        backgroundColor: palette.bgDark,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: palette.accent, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Blind Assistant",
          style: AppTheme.titleStyle(
            color: palette.accent,
            fontWeight: FontWeight.w900,
            fontSize: 17,
            letterSpacing: 0.5,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Change Theme',
            icon: FaIcon(FontAwesomeIcons.palette, color: palette.accent, size: 17),
            onPressed: () => ThemeSelectorSheet.show(context),
          ),
          // Model Offline Manager Button
          IconButton(
            tooltip: "Offline AI Model Manager",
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
          // Settings Button
          IconButton(
            tooltip: "Hardware Settings",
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
                        color: palette.bgCard,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: blindProvider.isMonitoringFall
                              ? palette.successEmerald.withValues(alpha: 0.6)
                              : palette.alertRed.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: blindProvider.isMonitoringFall
                                  ? palette.successEmerald
                                  : palette.alertRed,
                              boxShadow: [
                                BoxShadow(
                                  color: (blindProvider.isMonitoringFall
                                          ? palette.successEmerald
                                          : palette.alertRed)
                                      .withValues(alpha: 0.7),
                                  blurRadius: 6,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                          )
                              .animate(onPlay: (c) => c.repeat(reverse: true))
                              .scale(begin: const Offset(0.9, 0.9), end: const Offset(1.2, 1.2)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              blindProvider.settings.useOnDeviceModel
                                  ? (blindProvider.isModelDownloaded
                                      ? "OFFLINE MOONDREAM (READY)"
                                      : "ON-DEVICE AI (ACTIVE)")
                                  : "SERVER CLOUD VISION",
                              style: AppTheme.monoStyle(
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
                          // Live G-Force Gauge Badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: palette.accentSecondary.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: palette.accentSecondary.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FaIcon(FontAwesomeIcons.waveSquare, size: 10, color: palette.accentSecondary),
                                const SizedBox(width: 5),
                                Text(
                                  "${blindProvider.liveAccelMagnitude.toStringAsFixed(2)} G",
                                  style: AppTheme.monoStyle(
                                    color: palette.accentSecondary,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 8),

                    // Family Parent-Child Pairing Code Strip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: palette.accent.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: palette.accent.withValues(alpha: 0.45),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              FaIcon(FontAwesomeIcons.peopleRoof, color: palette.accent, size: 16),
                              const SizedBox(width: 8),
                              const Text(
                                "PAIR CODE: ",
                                style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                blindProvider.pairingCode,
                                style: AppTheme.monoStyle(
                                  color: palette.accent,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2.5,
                                ),
                              ),
                            ],
                          ),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: palette.accent,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              elevation: 0,
                            ),
                            onPressed: () => blindProvider.speakPairingCode(),
                            icon: const Icon(Icons.volume_up_rounded, size: 16, color: Colors.black),
                            label: const Text(
                              "SPEAK CODE",
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.black),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 8),

                    // Prominent Download Moondream AI Model Banner
                    GestureDetector(
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (_) => ModelManagerDialog(
                            settings: blindProvider.settings,
                            onModelStatusChanged: () => blindProvider.refreshModelStatus(),
                          ),
                        );
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: blindProvider.isModelDownloaded
                                ? [const Color(0xFF065F46), const Color(0xFF047857)]
                                : [const Color(0xFFB45309), const Color(0xFFD97706)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: blindProvider.isModelDownloaded ? Colors.greenAccent : const Color(0xFFFDE68A),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: (blindProvider.isModelDownloaded ? Colors.green : Colors.amber).withValues(alpha: 0.3),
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
                                blindProvider.isModelDownloaded ? Icons.check_circle_rounded : Icons.cloud_download_rounded,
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
                                    blindProvider.isModelDownloaded
                                        ? "MOONDREAM AI: INSTALLED (OFFLINE READY)"
                                        : "DOWNLOAD MOONDREAM AI (OFFLINE)",
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    blindProvider.isModelDownloaded
                                        ? "Model weights active. Tap to view / manage."
                                        : "Tap here to download model weights from Hugging Face.",
                                    style: const TextStyle(color: Colors.white, fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 14),
                          ],
                        ),
                      ),
                    ),

                    // Camera Viewport HUD Preview (Phone Camera or ESP32-CAM)
                    Expanded(
                      flex: 3,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF0C101A),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: palette.accent.withValues(alpha: 0.35),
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
                                          color: palette.accent.withValues(alpha: 0.08),
                                          border: Border.all(color: palette.accent.withValues(alpha: 0.2)),
                                        ),
                                        child: FaIcon(
                                          FontAwesomeIcons.video,
                                          size: 36,
                                          color: palette.accent.withValues(alpha: 0.7),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        blindProvider.settings.esp32Url.isNotEmpty
                                            ? "Streaming from ESP32-CAM Goggles\n${blindProvider.settings.esp32Url}"
                                            : "Camera Ready â€¢ Tap anywhere to scan",
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.75),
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
                                child: _buildHudBracket(palette, isTop: true, isLeft: true),
                              ),
                              Positioned(
                                top: 12,
                                right: 12,
                                child: _buildHudBracket(palette, isTop: true, isLeft: false),
                              ),
                              Positioned(
                                bottom: 64,
                                left: 12,
                                child: _buildHudBracket(palette, isTop: false, isLeft: true),
                              ),
                              Positioned(
                                bottom: 64,
                                right: 12,
                                child: _buildHudBracket(palette, isTop: false, isLeft: false),
                              ),

                              // Overlay instruction pill
                              Positioned(
                                bottom: 12,
                                left: 16,
                                right: 16,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.88),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: palette.accent.withValues(alpha: 0.65),
                                      width: 1.2,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      FaIcon(FontAwesomeIcons.handPointer, color: palette.accent, size: 14)
                                          .animate(onPlay: (c) => c.repeat(reverse: true))
                                          .scale(begin: const Offset(1, 1), end: const Offset(1.2, 1.2)),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          "TAP ANYWHERE ON SCREEN TO ANALYZE",
                                          textAlign: TextAlign.center,
                                          style: AppTheme.monoStyle(
                                            color: palette.accent,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 11,
                                            letterSpacing: 0.6,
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
                                    color: Colors.black.withValues(alpha: 0.82),
                                  ),
                                  child: Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          width: 50,
                                          height: 50,
                                          child: CircularProgressIndicator(
                                            color: palette.accent,
                                            strokeWidth: 4,
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          "Analyzing Scene Ahead...",
                                          style: AppTheme.titleStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          "Moondream VLM AI Vision Engine",
                                          style: TextStyle(
                                            color: palette.accent,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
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
                    ),

                    const SizedBox(height: 10),

                    // Spoken Guidance Result Banner
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: blindProvider.lastResult?.isHazard == true
                            ? palette.alertRedBg
                            : palette.bgCard,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: blindProvider.lastResult?.isHazard == true
                              ? palette.alertRed
                              : palette.accent,
                          width: 1.8,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: (blindProvider.lastResult?.isHazard == true
                                    ? palette.alertRed
                                    : palette.accent)
                                .withValues(alpha: 0.15),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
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
                                      ? palette.alertRed.withValues(alpha: 0.2)
                                      : palette.accent.withValues(alpha: 0.2),
                                ),
                                child: FaIcon(
                                  blindProvider.lastResult?.isHazard == true
                                      ? FontAwesomeIcons.triangleExclamation
                                      : FontAwesomeIcons.volumeHigh,
                                  color: blindProvider.lastResult?.isHazard == true
                                      ? palette.alertRed
                                      : palette.accent,
                                  size: 15,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  blindProvider.lastResult?.isHazard == true
                                      ? "âš ï¸ HAZARD DETECTED"
                                      : "AUDIO NARRATION",
                                  style: AppTheme.monoStyle(
                                    color: blindProvider.lastResult?.isHazard == true
                                        ? palette.alertRed
                                        : palette.accent,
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
                          const SizedBox(height: 8),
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
                            height: 52,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: palette.accent,
                                foregroundColor: Colors.black,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                elevation: 3,
                              ),
                              onPressed: () => blindProvider.analyzeAhead(promptType: "navigation"),
                              icon: const FaIcon(FontAwesomeIcons.eye, size: 20, color: Colors.black),
                              label: const Text(
                                "DESCRIBE AHEAD",
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                  letterSpacing: 0.5,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 52,
                          width: 58,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: palette.alertRed,
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              elevation: 3,
                            ),
                            onPressed: () => blindProvider.analyzeAhead(promptType: "hazard_check"),
                            child: const FaIcon(FontAwesomeIcons.stairs, size: 22, color: Colors.white),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // 1-Tap Emergency SOS Panic Button
                    SizedBox(
                      height: 48,
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFEF4444),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 4,
                        ),
                        onPressed: () {
                          IoTSensorService().triggerSimulatedSOS();
                          blindProvider.triggerManualSos();
                        },
                        icon: const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 20),
                        label: const Text(
                          "🚨 1-TAP EMERGENCY SOS PANIC",
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, letterSpacing: 0.8),
                        ),
                      ),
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
                                    ? palette.successEmerald
                                    : Colors.white24,
                              ),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            onPressed: () => blindProvider.toggleAutoNarration(),
                            icon: Icon(
                              blindProvider.settings.autoNarration ? Icons.sync_rounded : Icons.sync_disabled_rounded,
                              color: blindProvider.settings.autoNarration ? palette.successEmerald : Colors.white60,
                              size: 16,
                            ),
                            label: Text(
                              blindProvider.settings.autoNarration ? "AUTO-VOICE ON" : "AUTO-VOICE OFF",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: blindProvider.settings.autoNarration ? palette.successEmerald : Colors.white70,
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
                            icon: Icon(Icons.play_circle_outline_rounded, size: 16, color: palette.alertRed),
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
            _buildFallCountdownOverlay(context, blindProvider, palette),
        ],
      ),
    );
  }

  Widget _buildHudBracket(AppThemePalette palette, {required bool isTop, required bool isLeft}) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        border: Border(
          top: isTop ? BorderSide(color: palette.accent, width: 2.5) : BorderSide.none,
          bottom: !isTop ? BorderSide(color: palette.accent, width: 2.5) : BorderSide.none,
          left: isLeft ? BorderSide(color: palette.accent, width: 2.5) : BorderSide.none,
          right: !isLeft ? BorderSide(color: palette.accent, width: 2.5) : BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildFallCountdownOverlay(
    BuildContext context,
    BlindUserProvider provider,
    AppThemePalette palette,
  ) {
    final double percent = (provider.countdownSecondsRemaining / 10.0).clamp(0.0, 1.0);

    return Container(
      color: const Color(0xF2450505),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FaIcon(FontAwesomeIcons.triangleExclamation, size: 68, color: palette.alertRed)
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .scale(begin: const Offset(0.9, 0.9), end: const Offset(1.15, 1.15)),
              const SizedBox(height: 14),
              const Text(
                "ðŸš¨ FALL DETECTED! ðŸš¨",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                "Are you okay? If you do not cancel, an emergency alert with live scene photos and GPS coordinates will be sent to your Caretaker.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Colors.white70, height: 1.4),
              ),
              const SizedBox(height: 24),

              // Animated Circular Percent Indicator Countdown
              CircularPercentIndicator(
                radius: 70.0,
                lineWidth: 10.0,
                animation: false,
                percent: percent,
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "${provider.countdownSecondsRemaining}",
                      style: AppTheme.monoStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const Text(
                      "SECONDS",
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Colors.white60,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
                circularStrokeCap: CircularStrokeCap.round,
                progressColor: provider.countdownSecondsRemaining <= 3
                    ? palette.alertRed
                    : palette.accent,
                backgroundColor: Colors.white12,
              ),

              const SizedBox(height: 28),

              // Giant Tactile "I AM OK" Cancel Button
              SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 8,
                    shadowColor: Colors.black.withValues(alpha: 0.6),
                  ),
                  onPressed: () => provider.cancelFallCountdown(),
                  icon: const FaIcon(FontAwesomeIcons.hand, color: Colors.black, size: 24),
                  label: const Text(
                    "I AM OK (CANCEL ALERT)",
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                      color: Colors.black,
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
