import 'package:flutter/material.dart';
import '../models/iot_telemetry.dart';

class TelemetryGrid extends StatelessWidget {
  final IoTTelemetry telemetry;

  const TelemetryGrid({
    super.key,
    required this.telemetry,
  });

  static const Color accentColor = Color(0xFF38BDF8);
  static const Color safeGreen = Color(0xFF10B981);
  static const Color alertOrange = Color(0xFFF59E0B);
  static const Color alertRed = Color(0xFFEF4444);
  static const Color bgCard = Color(0xFF131B2E);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                icon: Icons.favorite_rounded,
                iconColor: const Color(0xFFFF4D6D),
                title: 'HEART RATE',
                value: '${telemetry.heartRate}',
                unit: 'BPM',
                subtitle: telemetry.heartRate > 100
                    ? 'Elevated'
                    : telemetry.heartRate < 60
                        ? 'Low'
                        : 'Resting / Normal',
                subtitleColor: telemetry.heartRate > 100
                    ? alertOrange
                    : safeGreen,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                icon: Icons.battery_charging_full_rounded,
                iconColor: telemetry.batteryPercent > 20
                    ? safeGreen
                    : alertRed,
                title: 'DEVICE BATTERY',
                value: '${telemetry.batteryPercent}',
                unit: '%',
                subtitle: telemetry.batteryPercent > 20 ? 'Optimal' : 'Low Battery!',
                subtitleColor: telemetry.batteryPercent > 20
                    ? safeGreen
                    : alertRed,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                icon: Icons.speed_rounded,
                iconColor: accentColor,
                title: 'ACCELERATION',
                value: telemetry.totalAcceleration.toStringAsFixed(1),
                unit: 'm/s²',
                subtitle: telemetry.totalAcceleration > 25.0
                    ? 'High Impact!'
                    : 'Normal (1g ≈ 9.8)',
                subtitleColor: telemetry.totalAcceleration > 25.0
                    ? alertRed
                    : Colors.white60,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                icon: Icons.directions_walk_rounded,
                iconColor: const Color(0xFFFFB703),
                title: 'MOVEMENT',
                value: '${telemetry.steps}',
                unit: 'steps',
                subtitle: 'Active Pedometer',
                subtitleColor: const Color(0xFFFFB703),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String value;
  final String unit;
  final String subtitle;
  final Color subtitleColor;

  const _MetricCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.unit,
    required this.subtitle,
    required this.subtitleColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF131B2E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'monospace',
                ),
              ),
              const SizedBox(width: 4),
              Text(
                unit,
                style: const TextStyle(
                  color: Colors.white38,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              color: subtitleColor,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
