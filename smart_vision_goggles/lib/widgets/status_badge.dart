import 'package:flutter/material.dart';
import '../models/iot_telemetry.dart';

class StatusBadge extends StatelessWidget {
  final DeviceSafetyStatus status;

  const StatusBadge({
    super.key,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    Color badgeColor;
    String label;
    IconData icon;

    switch (status) {
      case DeviceSafetyStatus.normal:
        badgeColor = const Color(0xFF10B981);
        label = 'NORMAL • SAFE';
        icon = Icons.check_circle_outline_rounded;
        break;
      case DeviceSafetyStatus.fallDetected:
        badgeColor = const Color(0xFFEF4444);
        label = 'FALL DETECTED!';
        icon = Icons.personal_injury_rounded;
        break;
      case DeviceSafetyStatus.sosTriggered:
        badgeColor = const Color(0xFFEF4444);
        label = 'SOS PANIC ACTIVE';
        icon = Icons.warning_amber_rounded;
        break;
      case DeviceSafetyStatus.highImpact:
        badgeColor = const Color(0xFFF59E0B);
        label = 'HIGH IMPACT';
        icon = Icons.flash_on_rounded;
        break;
      case DeviceSafetyStatus.offline:
        badgeColor = const Color(0xFF94A3B8);
        label = 'DEVICE OFFLINE';
        icon = Icons.cloud_off_rounded;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: badgeColor.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: badgeColor, size: 14),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: badgeColor,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}
