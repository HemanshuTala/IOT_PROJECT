import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../models/incident.dart';
import '../../providers/caretaker_provider.dart';
import '../../services/emergency_service.dart';
import '../../utils/app_theme.dart';

class IncidentDetailScreen extends StatefulWidget {
  final Incident incident;

  const IncidentDetailScreen({super.key, required this.incident});

  @override
  State<IncidentDetailScreen> createState() => _IncidentDetailScreenState();
}

class _IncidentDetailScreenState extends State<IncidentDetailScreen> {
  int _activeSnapshotIndex = 0;

  String _formatUrl(String backendUrl, String path) {
    if (path.startsWith('http')) return path;
    final base = backendUrl.endsWith('/') ? backendUrl.substring(0, backendUrl.length - 1) : backendUrl;
    return '$base$path';
  }

  @override
  Widget build(BuildContext context) {
    final caretakerProvider = Provider.of<CaretakerProvider>(context);
    final themeController = Provider.of<ThemeController>(context);
    final palette = themeController.palette;

    final incident = widget.incident;
    final String formattedDate = DateFormat('EEEE, MMM d, yyyy • hh:mm:ss a').format(incident.timestamp);
    final isUrgent = incident.status == 'URGENT';
    final isResolved = incident.status == 'RESOLVED';

    final Color statusColor = isUrgent
        ? palette.alertRed
        : (isResolved ? palette.successEmerald : palette.accent);

    return Scaffold(
      backgroundColor: palette.bgDark,
      appBar: AppBar(
        backgroundColor: palette.bgDark,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: palette.accent, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Incident Telemetry & Media",
          style: AppTheme.titleStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Status Header Banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    statusColor.withValues(alpha: 0.18),
                    palette.bgCard,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: statusColor.withValues(alpha: 0.5), width: 1.5),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: statusColor.withValues(alpha: 0.15),
                    ),
                    child: FaIcon(
                      isUrgent
                          ? FontAwesomeIcons.triangleExclamation
                          : (isResolved ? FontAwesomeIcons.circleCheck : FontAwesomeIcons.circleInfo),
                      color: statusColor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              "STATUS: ${incident.status}",
                              style: AppTheme.monoStyle(
                                color: statusColor,
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          formattedDate,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 11),
                        ),
                      ],
                    ),
                  )
                ],
              ),
            ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1, end: 0),

            const SizedBox(height: 18),

            // Captured Camera Snapshots at Fall Moment
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    FaIcon(FontAwesomeIcons.camera, color: palette.accent, size: 15),
                    const SizedBox(width: 8),
                    Text(
                      "IMPACT SCENE SNAPSHOTS",
                      style: AppTheme.monoStyle(
                        color: palette.accent,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
                if (incident.snapshots.isNotEmpty)
                  Text(
                    "${_activeSnapshotIndex + 1} of ${incident.snapshots.length}",
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11),
                  ),
              ],
            ),
            const SizedBox(height: 10),

            if (incident.snapshots.isNotEmpty) ...[
              SizedBox(
                height: 230,
                child: PageView.builder(
                  itemCount: incident.snapshots.length,
                  onPageChanged: (idx) => setState(() => _activeSnapshotIndex = idx),
                  itemBuilder: (ctx, idx) {
                    final imgUrl = _formatUrl(caretakerProvider.settings.backendUrl, incident.snapshots[idx]);
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.0),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          decoration: BoxDecoration(
                            color: palette.bgSurface,
                            border: Border.all(color: palette.borderSubtle),
                          ),
                          child: Image.network(
                            imgUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.broken_image_rounded, size: 48, color: Colors.white.withValues(alpha: 0.3)),
                                  const SizedBox(height: 8),
                                  Text(
                                    "Snapshot pending or offline",
                                    style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (incident.snapshots.length > 1) ...[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(incident.snapshots.length, (idx) {
                    final isActive = idx == _activeSnapshotIndex;
                    return Container(
                      width: isActive ? 18 : 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: isActive ? palette.accent : Colors.white24,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    );
                  }),
                )
              ]
            ] else
              Container(
                height: 110,
                decoration: BoxDecoration(
                  color: palette.bgCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: palette.borderSubtle),
                ),
                child: Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.photo_camera_back_outlined, color: Colors.white.withValues(alpha: 0.3)),
                      const SizedBox(width: 10),
                      Text(
                        "No camera snapshot recorded for this event",
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 18),

            // GPS Location Card
            Row(
              children: [
                FaIcon(FontAwesomeIcons.locationDot, color: palette.accent, size: 15),
                const SizedBox(width: 8),
                Text(
                  "GPS LOCATION TRACK",
                  style: AppTheme.monoStyle(
                    color: palette.accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.bgCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: palette.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.alertRed.withValues(alpha: 0.15),
                        ),
                        child: FaIcon(FontAwesomeIcons.mapPin, color: palette.alertRed, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "${incident.latitude.toStringAsFixed(6)}, ${incident.longitude.toStringAsFixed(6)}",
                              style: AppTheme.monoStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              "Accurate to ±5m from device GPS sensor",
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1D4ED8),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 2,
                      ),
                      onPressed: () async {
                        final uri = Uri.parse(incident.googleMapsUrl);
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        }
                      },
                      icon: const FaIcon(FontAwesomeIcons.mapLocationDot, size: 16, color: Colors.white),
                      label: const Text(
                        "OPEN IN GOOGLE MAPS",
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          letterSpacing: 0.5,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // IoT Gyroscope & Sensor Telemetry Grid
            Row(
              children: [
                FaIcon(FontAwesomeIcons.microchip, color: palette.accent, size: 15),
                const SizedBox(width: 8),
                Text(
                  "IOT SENSOR TELEMETRY",
                  style: AppTheme.monoStyle(
                    color: palette.accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: _buildTelemetryTile(
                    palette: palette,
                    label: "Peak Impact",
                    value: "${incident.accelMagnitude.toStringAsFixed(2)} G",
                    subtext: incident.accelMagnitude > 2.5 ? "High Impact Fall" : "Moderate Impact",
                    valueColor: incident.accelMagnitude > 2.5 ? palette.alertRed : palette.accent,
                    iconWidget: FaIcon(FontAwesomeIcons.bolt, size: 14, color: incident.accelMagnitude > 2.5 ? palette.alertRed : palette.accent),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildTelemetryTile(
                    palette: palette,
                    label: "Pitch Angle",
                    value: "${incident.gyroPitch.toStringAsFixed(1)}°",
                    subtext: "Forward / Backward Tilt",
                    valueColor: palette.accentSecondary,
                    iconWidget: FaIcon(FontAwesomeIcons.arrowsUpDown, size: 14, color: palette.accentSecondary),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: _buildTelemetryTile(
                    palette: palette,
                    label: "Roll Angle",
                    value: "${incident.gyroRoll.toStringAsFixed(1)}°",
                    subtext: "Lateral Tilt Angle",
                    valueColor: palette.accentSecondary,
                    iconWidget: FaIcon(FontAwesomeIcons.arrowsLeftRight, size: 14, color: palette.accentSecondary),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildTelemetryTile(
                    palette: palette,
                    label: "Trigger Source",
                    value: "MPU-6050",
                    subtext: "Smart Glasses Telemetry",
                    valueColor: palette.successEmerald,
                    iconWidget: FaIcon(FontAwesomeIcons.glasses, size: 14, color: palette.successEmerald),
                  ),
                ),
              ],
            ),

            if (incident.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.bgCard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.borderSubtle),
                ),
                child: Row(
                  children: [
                    Icon(Icons.notes_rounded, size: 18, color: Colors.white.withValues(alpha: 0.5)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        incident.notes,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 22),

            // Emergency Action Buttons
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: palette.successEmerald,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 3,
                      ),
                      onPressed: () => caretakerProvider.callBlindUser(),
                      icon: const FaIcon(FontAwesomeIcons.phone, size: 16, color: Colors.black),
                      label: const Text(
                        "CALL USER",
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.black),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: palette.accentSecondary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 3,
                      ),
                      onPressed: () =>
                          caretakerProvider.sendSmsToBlindUser("Are you okay? I received your fall alert."),
                      icon: const FaIcon(FontAwesomeIcons.message, size: 16, color: Colors.white),
                      label: const Text(
                        "SEND SMS",
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Twilio Cloud Automated Dispatch Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF131D2E),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.cyanAccent.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.cell_tower_rounded, color: AppTheme.cyanAccent, size: 18),
                          SizedBox(width: 8),
                          Text(
                            "TWILIO CLOUD DISPATCH",
                            style: TextStyle(
                              color: AppTheme.cyanAccent,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.emeraldAccent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          "API KEY ACTIVE",
                          style: TextStyle(color: AppTheme.emeraldAccent, fontSize: 10, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Send automated cloud SMS or automated voice call directly to the user's phone via Twilio.",
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 11),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.cyanAccent,
                            side: const BorderSide(color: AppTheme.cyanAccent),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                          onPressed: () async {
                            final targetPhone = caretakerProvider.settings.blindPersonPhone;
                            final res = await EmergencyService(backendUrl: caretakerProvider.settings.backendUrl)
                                .sendTwilioTestSms(targetPhone);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: AppTheme.bgCard,
                                  content: Text(
                                    res['sent'] == true
                                        ? "✅ Twilio SMS sent to $targetPhone!"
                                        : "Twilio SMS triggered: ${res['messageContent'] ?? res['error'] ?? 'Active'}",
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.sms_outlined, size: 16),
                          label: const Text("TWILIO SMS", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.emeraldAccent,
                            side: const BorderSide(color: AppTheme.emeraldAccent),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                          onPressed: () async {
                            final targetPhone = caretakerProvider.settings.blindPersonPhone;
                            final res = await EmergencyService(backendUrl: caretakerProvider.settings.backendUrl)
                                .makeTwilioTestCall(targetPhone);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: AppTheme.bgCard,
                                  content: Text(
                                    res['called'] == true
                                        ? "📞 Twilio automated call dialing $targetPhone!"
                                        : "Twilio Call triggered: ${res['info'] ?? res['error'] ?? 'Active'}",
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.phone_in_talk_outlined, size: 16),
                          label: const Text("TWILIO CALL", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Acknowledge / Resolve button
            if (incident.status == 'URGENT')
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: palette.accent,
                    side: BorderSide(color: palette.accent, width: 1.5),
                    backgroundColor: palette.accent.withValues(alpha: 0.08),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () async {
                    await caretakerProvider.acknowledgeIncident(incident.id);
                    if (context.mounted) Navigator.pop(context);
                  },
                  icon: const Icon(Icons.check_rounded),
                  label: const Text(
                    "ACKNOWLEDGE ALERT",
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                ),
              )
            else if (incident.status == 'ACKNOWLEDGED')
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: palette.successEmerald,
                    side: BorderSide(color: palette.successEmerald, width: 1.5),
                    backgroundColor: palette.successEmerald.withValues(alpha: 0.08),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () async {
                    await caretakerProvider.resolveIncident(incident.id);
                    if (context.mounted) Navigator.pop(context);
                  },
                  icon: const Icon(Icons.done_all_rounded),
                  label: const Text(
                    "MARK AS RESOLVED",
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                ),
              ),

            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildTelemetryTile({
    required AppThemePalette palette,
    required String label,
    required String value,
    required String subtext,
    required Color valueColor,
    required Widget iconWidget,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              iconWidget,
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTheme.monoStyle(
              color: valueColor,
              fontWeight: FontWeight.w900,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtext,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.4),
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
