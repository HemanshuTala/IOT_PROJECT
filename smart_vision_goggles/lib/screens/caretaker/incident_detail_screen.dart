import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import '../../models/incident.dart';
import '../../providers/caretaker_provider.dart';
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
    final incident = widget.incident;
    final String formattedDate = DateFormat('EEEE, MMM d, yyyy • hh:mm:ss a').format(incident.timestamp);
    final isUrgent = incident.status == 'URGENT';
    final isResolved = incident.status == 'RESOLVED';

    final Color statusColor = isUrgent
        ? AppTheme.roseAlert
        : (isResolved ? AppTheme.emeraldAccent : AppTheme.amberAccent);

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppTheme.cyanAccent, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Incident Telemetry & Media",
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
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
                    AppTheme.bgCard,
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
                    child: Icon(
                      isUrgent
                          ? Icons.warning_amber_rounded
                          : (isResolved ? Icons.check_circle_rounded : Icons.info_outline_rounded),
                      color: statusColor,
                      size: 28,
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
                              style: TextStyle(
                                color: statusColor,
                                fontWeight: FontWeight.w900,
                                fontSize: 15,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          formattedDate,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12),
                        ),
                      ],
                    ),
                  )
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Captured Camera Snapshots at Fall Moment
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.camera_alt_rounded, color: AppTheme.cyanAccent, size: 18),
                    SizedBox(width: 8),
                    Text(
                      "IMPACT SCENE SNAPSHOTS",
                      style: TextStyle(
                        color: AppTheme.cyanAccent,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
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
                            color: const Color(0xFF0F172A),
                            border: Border.all(color: AppTheme.borderSubtle),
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
                        color: isActive ? AppTheme.cyanAccent : Colors.white24,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    );
                  }),
                )
              ]
            ] else
              Container(
                height: 120,
                decoration: BoxDecoration(
                  color: AppTheme.bgCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderSubtle),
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

            const SizedBox(height: 20),

            // GPS Location Card
            const Row(
              children: [
                Icon(Icons.location_on_rounded, color: AppTheme.cyanAccent, size: 18),
                SizedBox(width: 8),
                Text(
                  "GPS LOCATION TRACK",
                  style: TextStyle(
                    color: AppTheme.cyanAccent,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.bgCard,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.borderSubtle),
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
                          color: AppTheme.roseAlert.withValues(alpha: 0.15),
                        ),
                        child: const Icon(Icons.pin_drop_rounded, color: AppTheme.roseAlert, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "${incident.latitude.toStringAsFixed(6)}, ${incident.longitude.toStringAsFixed(6)}",
                              style: const TextStyle(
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
                      icon: const Icon(Icons.map_rounded, size: 18),
                      label: const Text(
                        "OPEN IN GOOGLE MAPS",
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, letterSpacing: 0.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // IoT Gyroscope & Sensor Telemetry Grid
            const Row(
              children: [
                Icon(Icons.sensors_rounded, color: AppTheme.cyanAccent, size: 18),
                SizedBox(width: 8),
                Text(
                  "IOT SENSOR TELEMETRY",
                  style: TextStyle(
                    color: AppTheme.cyanAccent,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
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
                    label: "Peak Impact",
                    value: "${incident.accelMagnitude.toStringAsFixed(2)} G",
                    subtext: incident.accelMagnitude > 2.5 ? "High Impact" : "Moderate",
                    valueColor: incident.accelMagnitude > 2.5 ? AppTheme.roseAlert : AppTheme.amberAccent,
                    icon: Icons.flash_on_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildTelemetryTile(
                    label: "Pitch Angle",
                    value: "${incident.gyroPitch.toStringAsFixed(1)}°",
                    subtext: "Forward / Back Tilt",
                    valueColor: AppTheme.cyanAccent,
                    icon: Icons.screen_rotation_rounded,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: _buildTelemetryTile(
                    label: "Roll Angle",
                    value: "${incident.gyroRoll.toStringAsFixed(1)}°",
                    subtext: "Side Lateral Tilt",
                    valueColor: AppTheme.cyanAccent,
                    icon: Icons.sync_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildTelemetryTile(
                    label: "Trigger Source",
                    value: "Gyro + Accel",
                    subtext: "Goggles Sensor",
                    valueColor: AppTheme.emeraldAccent,
                    icon: Icons.memory_rounded,
                  ),
                ),
              ],
            ),

            if (incident.notes.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.bgCard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderSubtle),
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

            const SizedBox(height: 24),

            // Emergency Action Buttons
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.emeraldAccent,
                        foregroundColor: const Color(0xFF0A0E17),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 3,
                      ),
                      onPressed: () => caretakerProvider.callBlindUser(),
                      icon: const Icon(Icons.phone_rounded, size: 20),
                      label: const Text(
                        "CALL USER",
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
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
                        backgroundColor: const Color(0xFF0284C7),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 3,
                      ),
                      onPressed: () =>
                          caretakerProvider.sendSmsToBlindUser("Are you okay? I received your fall alert."),
                      icon: const Icon(Icons.chat_bubble_rounded, size: 18),
                      label: const Text(
                        "SEND SMS",
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Acknowledge / Resolve button
            if (incident.status == 'URGENT')
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.amberAccent,
                    side: const BorderSide(color: AppTheme.amberAccent, width: 1.5),
                    backgroundColor: AppTheme.amberAccent.withValues(alpha: 0.08),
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
                    foregroundColor: AppTheme.emeraldAccent,
                    side: const BorderSide(color: AppTheme.emeraldAccent, width: 1.5),
                    backgroundColor: AppTheme.emeraldAccent.withValues(alpha: 0.08),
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
    required String label,
    required String value,
    required String subtext,
    required Color valueColor,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderSubtle),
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
              Icon(icon, size: 16, color: valueColor),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontWeight: FontWeight.w900,
              fontSize: 18,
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
