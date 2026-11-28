import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/sensor_data.dart';
import '../theme/app_theme.dart';

/// Clean white section container with hairline border (no heavy shadows).
class CleanSection extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const CleanSection({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: child,
    );
  }
}

/// Minimal inline status dot + label.
class StatusDot extends StatefulWidget {
  final bool active;
  final String label;
  final Color activeColor;

  const StatusDot({
    super.key,
    required this.active,
    required this.label,
    this.activeColor = AppColors.green,
  });

  @override
  State<StatusDot> createState() => _StatusDotState();
}

class _StatusDotState extends State<StatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    if (widget.active) _ctrl.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant StatusDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    } else if (!widget.active && _ctrl.isAnimating) {
      _ctrl.stop();
      _ctrl.value = 1.0;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.active ? widget.activeColor : AppColors.inkMuted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FadeTransition(
          opacity: widget.active
              ? Tween<double>(begin: 0.45, end: 1.0).animate(_ctrl)
              : const AlwaysStoppedAnimation(1.0),
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: widget.active ? AppColors.ink : AppColors.inkSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

/// Clean camera feed frame without HUD clutter.
class CameraFeedBox extends StatelessWidget {
  final Uint8List? imageBytes;
  final bool isAnalyzing;
  final bool isConnected;
  final VoidCallback? onTap;
  final String emptyText;

  const CameraFeedBox({
    super.key,
    required this.imageBytes,
    this.isAnalyzing = false,
    this.isConnected = false,
    this.onTap,
    this.emptyText = 'Waiting for camera feed',
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 220,
        decoration: BoxDecoration(
          color: const Color(0xFF111827),
          borderRadius: BorderRadius.circular(12),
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
                    Icon(
                      LucideIcons.videoOff,
                      size: 26,
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      emptyText,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

            if (isConnected && imageBytes != null)
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'LIVE',
                    style: TextStyle(
                      color: Color(0xFF4ADE80),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),

            if (isAnalyzing)
              Container(
                color: Colors.black.withValues(alpha: 0.55),
                child: const Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Analyzing scene...',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Clean tabular telemetry readout for MPU6050.
class SensorReadoutTable extends StatelessWidget {
  final SensorData sensor;

  const SensorReadoutTable({super.key, required this.sensor});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _row(
          label: 'Accel (m/s²)',
          x: sensor.ax,
          y: sensor.ay,
          z: sensor.az,
          mag: sensor.accelMagnitude,
        ),
        const Divider(height: 16),
        _row(
          label: 'Gyro (rad/s)',
          x: sensor.gx,
          y: sensor.gy,
          z: sensor.gz,
          mag: sensor.gyroMagnitude,
        ),
      ],
    );
  }

  Widget _row({
    required String label,
    required double x,
    required double y,
    required double z,
    required double mag,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.inkSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _val('X', x),
              _val('Y', y),
              _val('Z', z),
              Text(
                '|${mag.toStringAsFixed(1)}|',
                style: AppTheme.mono(
                  fontSize: 11.5,
                  color: AppColors.inkSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _val(String axis, double v) {
    return Text(
      '$axis ${v.toStringAsFixed(1)}',
      style: AppTheme.mono(fontSize: 12.5, fontWeight: FontWeight.w600),
    );
  }
}
