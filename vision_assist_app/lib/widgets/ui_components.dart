import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/sensor_data.dart';
import '../theme/app_theme.dart';

/// Soft elevated white card (no harsh 1px border).
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.045),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Subtle animated live status dot.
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
      duration: const Duration(milliseconds: 1100),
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
              ? Tween<double>(begin: 0.4, end: 1.0).animate(_ctrl)
              : const AlwaysStoppedAnimation(1.0),
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: widget.active ? AppColors.ink : AppColors.inkSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

/// Unified Camera Feed module with integrated bottom status footer.
class CameraModule extends StatelessWidget {
  final Uint8List? imageBytes;
  final bool isAnalyzing;
  final bool isConnected;
  final String emptyText;
  final VoidCallback? onTap;
  final Widget footer;

  const CameraModule({
    super.key,
    required this.imageBytes,
    required this.footer,
    this.isAnalyzing = false,
    this.isConnected = false,
    this.emptyText = 'Waiting for camera feed',
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          GestureDetector(
            onTap: onTap,
            child: Container(
              height: 225,
              width: double.infinity,
              color: const Color(0xFF0B0F19),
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
                            size: 28,
                            color: Colors.white.withValues(alpha: 0.35),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            emptyText,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.65),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (isConnected && imageBytes != null)
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.circle,
                              size: 7,
                              color: Color(0xFF4ADE80),
                            ),
                            SizedBox(width: 5),
                            Text(
                              'LIVE',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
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
                                fontSize: 13.5,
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: footer,
          ),
        ],
      ),
    );
  }
}

/// Clean two-column MPU6050 sensor summary.
class SensorSummary extends StatelessWidget {
  final SensorData sensor;

  const SensorSummary({super.key, required this.sensor});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _MetricBlock(
            title: 'Accelerometer',
            unit: 'm/s²',
            magnitude: sensor.accelMagnitude,
            x: sensor.ax,
            y: sensor.ay,
            z: sensor.az,
          ),
        ),
        Container(
          width: 1,
          height: 54,
          color: AppColors.divider,
          margin: const EdgeInsets.symmetric(horizontal: 14),
        ),
        Expanded(
          child: _MetricBlock(
            title: 'Gyroscope',
            unit: 'rad/s',
            magnitude: sensor.gyroMagnitude,
            x: sensor.gx,
            y: sensor.gy,
            z: sensor.gz,
          ),
        ),
      ],
    );
  }
}

class _MetricBlock extends StatelessWidget {
  final String title;
  final String unit;
  final double magnitude;
  final double x;
  final double y;
  final double z;

  const _MetricBlock({
    required this.title,
    required this.unit,
    required this.magnitude,
    required this.x,
    required this.y,
    required this.z,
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
              title,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.inkSecondary,
              ),
            ),
            Text(
              unit,
              style: const TextStyle(fontSize: 11, color: AppColors.inkMuted),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          magnitude.toStringAsFixed(1),
          style: AppTheme.mono(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          '${x.toStringAsFixed(1)} · ${y.toStringAsFixed(1)} · ${z.toStringAsFixed(1)}',
          style: AppTheme.mono(fontSize: 11, color: AppColors.inkSecondary),
        ),
      ],
    );
  }
}
