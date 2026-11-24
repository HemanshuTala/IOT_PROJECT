import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import '../../models/incident.dart';
import '../../providers/caretaker_provider.dart';

class IncidentDetailScreen extends StatelessWidget {
  final Incident incident;

  const IncidentDetailScreen({super.key, required this.incident});

  String _formatUrl(String backendUrl, String path) {
    if (path.startsWith('http')) return path;
    final base = backendUrl.endsWith('/') ? backendUrl.substring(0, backendUrl.length - 1) : backendUrl;
    return '$base$path';
  }

  @override
  Widget build(BuildContext context) {
    final caretakerProvider = Provider.of<CaretakerProvider>(context);
    final String formattedDate = DateFormat('EEEE, MMM d, yyyy • hh:mm:ss a').format(incident.timestamp);

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text("Fall Incident Details", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Status Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: incident.status == 'URGENT'
                    ? const Color(0xFF7F1D1D)
                    : const Color(0xFF14532D),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: incident.status == 'URGENT' ? Colors.redAccent : Colors.greenAccent,
                  width: 1.5,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    incident.status == 'URGENT' ? Icons.warning_rounded : Icons.check_circle_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "STATUS: ${incident.status}",
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formattedDate,
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  )
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Captured Camera Snapshots at Fall Moment
            const Text(
              "📸 RECENT SCENE SNAPSHOTS (MOMENT OF FALL)",
              style: TextStyle(color: Color(0xFF38BDF8), fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1.0),
            ),
            const SizedBox(height: 8),

            if (incident.snapshots.isNotEmpty)
              SizedBox(
                height: 240,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: incident.snapshots.length,
                  separatorBuilder: (context, index) => const SizedBox(width: 12),
                  itemBuilder: (ctx, idx) {
                    final imgUrl = _formatUrl(caretakerProvider.settings.backendUrl, incident.snapshots[idx]);
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: 320,
                        color: const Color(0xFF1E293B),
                        child: Image.network(
                          imgUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.broken_image, size: 48, color: Colors.white38),
                                SizedBox(height: 8),
                                Text("Image snapshot pending/offline", style: TextStyle(color: Colors.white38, fontSize: 12)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              )
            else
              Container(
                height: 120,
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Text("No camera snapshot available for this incident", style: TextStyle(color: Colors.white38)),
                ),
              ),

            const SizedBox(height: 24),

            // GPS Location Card
            const Text(
              "📍 GPS MAP LOCATION",
              style: TextStyle(color: Color(0xFF38BDF8), fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1.0),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.location_on, color: Colors.redAccent, size: 24),
                      const SizedBox(width: 8),
                      Text(
                        "${incident.latitude.toStringAsFixed(5)}, ${incident.longitude.toStringAsFixed(5)}",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () async {
                        final uri = Uri.parse(incident.googleMapsUrl);
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        }
                      },
                      icon: const Icon(Icons.map, size: 18),
                      label: const Text("OPEN IN GOOGLE MAPS", style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // IoT Gyroscope & Sensor Telemetry Card
            const Text(
              "⚡ IOT SENSOR TELEMETRY",
              style: TextStyle(color: Color(0xFF38BDF8), fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 1.0),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  _buildTelemetryRow("Peak Impact G-Force", "${incident.accelMagnitude.toStringAsFixed(2)} G", Colors.orangeAccent),
                  const Divider(color: Colors.white12),
                  _buildTelemetryRow("Gyroscope Pitch Angle", "${incident.gyroPitch.toStringAsFixed(1)}°", Colors.white70),
                  const Divider(color: Colors.white12),
                  _buildTelemetryRow("Gyroscope Roll Angle", "${incident.gyroRoll.toStringAsFixed(1)}°", Colors.white70),
                  const Divider(color: Colors.white12),
                  _buildTelemetryRow("Incident Notes", incident.notes, Colors.white60),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Emergency Action Buttons
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => caretakerProvider.callBlindUser(),
                      icon: const Icon(Icons.phone),
                      label: const Text("CALL USER", style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3B82F6),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => caretakerProvider.sendSmsToBlindUser("Are you okay? I received your fall alert."),
                      icon: const Icon(Icons.sms),
                      label: const Text("SEND SMS", style: TextStyle(fontWeight: FontWeight.bold)),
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
                    foregroundColor: Colors.amberAccent,
                    side: const BorderSide(color: Colors.amberAccent),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    await caretakerProvider.acknowledgeIncident(incident.id);
                    if (context.mounted) Navigator.pop(context);
                  },
                  icon: const Icon(Icons.done),
                  label: const Text("ACKNOWLEDGE ALERT", style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              )
            else if (incident.status == 'ACKNOWLEDGED')
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.greenAccent,
                    side: const BorderSide(color: Colors.greenAccent),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    await caretakerProvider.resolveIncident(incident.id);
                    if (context.mounted) Navigator.pop(context);
                  },
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text("MARK AS RESOLVED", style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTelemetryRow(String label, String value, Color valueColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13)),
          Text(value, style: TextStyle(color: valueColor, fontWeight: FontWeight.bold, fontSize: 13)),
        ],
      ),
    );
  }
}
