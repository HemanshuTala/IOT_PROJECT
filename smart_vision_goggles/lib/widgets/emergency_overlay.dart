import 'package:flutter/material.dart';
import '../models/alert_event.dart';

class EmergencyAlertBanner extends StatelessWidget {
  final AlertEvent alert;
  final VoidCallback onAcknowledge;

  const EmergencyAlertBanner({
    super.key,
    required this.alert,
    required this.onAcknowledge,
  });

  static const Color alertRed = Color(0xFFEF4444);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2A0D12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: alertRed, width: 2),
        boxShadow: [
          BoxShadow(
            color: alertRed.withValues(alpha: 0.35),
            blurRadius: 16,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: alertRed,
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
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
                      alert.type == AlertType.fall
                          ? '🚨 CRITICAL FALL DETECTED!'
                          : '🚨 EMERGENCY SOS ALERT!',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      'Wearer: ${alert.childName} • Impact: ${alert.impactForceG != null ? "${alert.impactForceG}g" : "Severe"}',
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            alert.message,
            style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.3),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: alertRed,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: onAcknowledge,
              icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
              label: const Text(
                'ACKNOWLEDGE ALARM',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, letterSpacing: 0.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
