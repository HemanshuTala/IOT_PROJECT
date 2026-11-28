import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/sensor_data.dart';
import '../theme/app_theme.dart';
import 'app_svgs.dart';

/// Clean elevated surface card with subtle border and ambient shadow.
class SurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;
  final double borderRadius;

  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
    this.borderRadius = 18,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppColors.surface,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor ?? AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.textPrimary.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Animated pulsing status dot with label.
class LivePulseBadge extends StatelessWidget {
  final bool active;
  final String label;
  final Color activeColor;
  final Color inactiveColor;

  const LivePulseBadge({
    super.key,
    required this.active,
    required this.label,
    this.activeColor = AppColors.success,
    this.inactiveColor = AppColors.danger,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? activeColor : inactiveColor;
    final dot = Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: active
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.45),
                  blurRadius: 6,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        active
            ? dot
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .scale(
                  begin: const Offset(0.85, 0.85),
                  end: const Offset(1.25, 1.25),
                  duration: 900.ms,
                  curve: Curves.easeInOut,
                )
                .fade(begin: 0.65, end: 1.0, duration: 900.ms)
            : dot,
        const SizedBox(width: 7),
        Text(
          label,
          style: AppTheme.mono(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: color,
            letterSpacing: 0.6,
          ),
        ),
      ],
    );
  }
}

/// Section header with icon and uppercase tracking.
class SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color? iconColor;
  final Widget? trailing;

  const SectionHeader({
    super.key,
    required this.icon,
    required this.title,
    this.iconColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: (iconColor ?? AppColors.userAccent).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 15,
            color: iconColor ?? AppColors.userAccent,
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              letterSpacing: -0.1,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Styled live camera viewport with HUD corners and analyzing overlay.
class CameraViewport extends StatelessWidget {
  final Uint8List? imageBytes;
  final bool isAnalyzing;
  final bool isConnected;
  final VoidCallback? onTap;
  final String emptyLabel;
  final String? tapHint;

  const CameraViewport({
    super.key,
    required this.imageBytes,
    this.isAnalyzing = false,
    this.isConnected = false,
    this.onTap,
    this.emptyLabel = 'Waiting for camera feed...',
    this.tapHint,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 230,
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isAnalyzing
                ? AppColors.userAccent
                : AppColors.textPrimary.withValues(alpha: 0.12),
            width: isAnalyzing ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.textPrimary.withValues(alpha: 0.10),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imageBytes != null)
              Image.memory(
                imageBytes!,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              )
            else
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppSvgs.cameraStandby(size: 56)
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .fade(begin: 0.55, end: 1.0, duration: 1400.ms),
                    const SizedBox(height: 10),
                    Text(
                      emptyLabel,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

            // Top-left live badge
            Positioned(
              top: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.58),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
                child: LivePulseBadge(
                  active: isConnected && imageBytes != null,
                  label: isConnected && imageBytes != null ? 'LIVE' : 'STANDBY',
                  activeColor: const Color(0xFF34D399),
                  inactiveColor: const Color(0xFF94A3B8),
                ),
              ),
            ),

            // Bottom-right tap hint
            if (tapHint != null && !isAnalyzing)
              Positioned(
                bottom: 10,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.58),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.sparkles,
                        size: 12,
                        color: Color(0xFF93C5FD),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        tapHint!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Analyzing overlay
            if (isAnalyzing)
              Container(
                color: const Color(0xFF0F172A).withValues(alpha: 0.72),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.userAccent.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.userAccent.withValues(alpha: 0.6),
                          ),
                        ),
                        child: const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        ),
                      )
                          .animate(onPlay: (c) => c.repeat(reverse: true))
                          .scale(
                            begin: const Offset(0.95, 0.95),
                            end: const Offset(1.08, 1.08),
                            duration: 700.ms,
                          ),
                      const SizedBox(height: 12),
                      const Text(
                        'Analyzing scene with Moondream1...',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ).animate().fadeIn(duration: 200.ms),
          ],
        ),
      ),
    );
  }
}

/// Structured MPU6050 Accelerometer & Gyroscope telemetry readout.
class TelemetryGrid extends StatelessWidget {
  final SensorData sensor;

  const TelemetryGrid({super.key, required this.sensor});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _TelemetryRow(
          label: 'ACCEL (m/s²)',
          badge: '|a| ${sensor.accelMagnitude.toStringAsFixed(1)}',
          x: sensor.ax,
          y: sensor.ay,
          z: sensor.az,
          accent: AppColors.userAccent,
        ),
        const SizedBox(height: 10),
        _TelemetryRow(
          label: 'GYRO (rad/s)',
          badge: '|g| ${sensor.gyroMagnitude.toStringAsFixed(1)}',
          x: sensor.gx,
          y: sensor.gy,
          z: sensor.gz,
          accent: AppColors.parentAccent,
        ),
      ],
    );
  }
}

class _TelemetryRow extends StatelessWidget {
  final String label;
  final String badge;
  final double x;
  final double y;
  final double z;
  final Color accent;

  const _TelemetryRow({
    required this.label,
    required this.badge,
    required this.x,
    required this.y,
    required this.z,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: AppTheme.mono(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.textMuted,
                letterSpacing: 0.6,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                badge,
                style: AppTheme.mono(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(child: _AxisChip(axis: 'X', value: x)),
            const SizedBox(width: 8),
            Expanded(child: _AxisChip(axis: 'Y', value: y)),
            const SizedBox(width: 8),
            Expanded(child: _AxisChip(axis: 'Z', value: z)),
          ],
        ),
      ],
    );
  }
}

class _AxisChip extends StatelessWidget {
  final String axis;
  final double value;

  const _AxisChip({required this.axis, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            axis,
            style: AppTheme.mono(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.textMuted,
            ),
          ),
          Text(
            value.toStringAsFixed(1),
            style: AppTheme.mono(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// High-priority pulsing emergency alert banner.
class EmergencyAlertBanner extends StatelessWidget {
  final String message;
  final VoidCallback onDismiss;

  const EmergencyAlertBanner({
    super.key,
    required this.message,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFDC2626), Color(0xFFB91C1C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.danger.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              LucideIcons.triangleAlert,
              color: Colors.white,
              size: 20,
            ),
          )
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .scale(
                begin: const Offset(0.92, 0.92),
                end: const Offset(1.12, 1.12),
                duration: 600.ms,
              ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'EMERGENCY ALERT',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onDismiss,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'DISMISS',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    )
        .animate()
        .fadeIn(duration: 250.ms)
        .slideY(begin: -0.15, end: 0, curve: Curves.easeOutCubic);
  }
}
