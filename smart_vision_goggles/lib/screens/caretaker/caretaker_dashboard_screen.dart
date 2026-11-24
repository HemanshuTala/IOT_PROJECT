import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/caretaker_provider.dart';
import '../../models/incident.dart';
import '../../models/iot_telemetry.dart';
import '../../services/iot_sensor_service.dart';
import '../../widgets/telemetry_tile.dart';
import '../../widgets/status_badge.dart';
import 'incident_detail_screen.dart';
import 'pair_child_dialog.dart';
import '../common/twilio_cloud_dialog.dart';
import '../blind_person/iot_settings_dialog.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class CaretakerDashboardScreen extends StatefulWidget {
  const CaretakerDashboardScreen({super.key});

  @override
  State<CaretakerDashboardScreen> createState() => _CaretakerDashboardScreenState();
}

class _CaretakerDashboardScreenState extends State<CaretakerDashboardScreen> {
  String _selectedFilter = 'ALL'; // 'ALL', 'URGENT', 'RESOLVED'

  String _formatUrl(String backendUrl, String path) {
    if (path.startsWith('http')) return path;
    final base = backendUrl.endsWith('/') ? backendUrl.substring(0, backendUrl.length - 1) : backendUrl;
    return '$base$path';
  }

  @override
  Widget build(BuildContext context) {
    final caretakerProvider = Provider.of<CaretakerProvider>(context);

    // Apply Filter
    final filteredIncidents = caretakerProvider.incidents.where((i) {
      if (_selectedFilter == 'URGENT') return i.status == 'URGENT';
      if (_selectedFilter == 'RESOLVED') return i.status == 'RESOLVED' || i.status == 'ACKNOWLEDGED';
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF090D16),
      appBar: AppBar(
        backgroundColor: const Color(0xFF131B2E),
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF38BDF8), size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Caretaker Guardian",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
            letterSpacing: 0.3,
          ),
        ),
        actions: [
          IconButton(
            tooltip: "Twilio Cloud SMS & Voice Setup",
            icon: const FaIcon(FontAwesomeIcons.commentSms, color: Color(0xFFF22F46), size: 18),
            onPressed: () {
              TwilioCloudDialog.show(
                context,
                backendUrl: caretakerProvider.settings.backendUrl,
                caretakerPhone: caretakerProvider.settings.caretakerPhone,
              );
            },
          ),
          IconButton(
            tooltip: "Link New Ward / Child",
            icon: const Icon(Icons.person_add_alt_1_rounded, color: Color(0xFF38BDF8)),
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) => const PairChildDialog(),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
            onPressed: () => caretakerProvider.refreshIncidents(),
          ),
          IconButton(
            icon: const Icon(Icons.tune_rounded, color: Colors.white70),
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) => IotSettingsDialog(
                  settings: caretakerProvider.settings,
                  onSaved: (s) {
                    caretakerProvider.settings = s;
                    caretakerProvider.refreshIncidents();
                  },
                ),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => caretakerProvider.refreshIncidents(),
        color: const Color(0xFF38BDF8),
        backgroundColor: const Color(0xFF131B2E),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // URGENT ALERT BANNER (If active unacknowledged fall detected!)
              if (caretakerProvider.hasActiveUrgent) ...[
                _buildUrgentBanner(context, caretakerProvider, caretakerProvider.activeUrgentIncident!),
                const SizedBox(height: 16),
              ],

              // Summary Metrics Row
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      title: "MONITORED USER",
                      value: caretakerProvider.settings.userName.isNotEmpty
                          ? caretakerProvider.settings.userName
                          : "User",
                      subtitle: caretakerProvider.hasActiveUrgent ? "ðŸš¨ FALL ALERT" : "â— SAFE & ACTIVE",
                      statusColor: caretakerProvider.hasActiveUrgent
                          ? const Color(0xFFEF4444)
                          : const Color(0xFF10B981),
                      icon: Icons.person_rounded,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricCard(
                      title: "FALL INCIDENTS",
                      value: "${caretakerProvider.incidents.length}",
                      subtitle: "Synced to MongoDB",
                      statusColor: const Color(0xFF38BDF8),
                      icon: Icons.history_rounded,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Linked Wards / Children Multi-Ward Scaling Strip
              if (caretakerProvider.linkedChildren.isNotEmpty) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "MONITORED WARDS",
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        foregroundColor: const Color(0xFF38BDF8),
                      ),
                      icon: const Icon(Icons.add_link_rounded, size: 16),
                      label: const Text("Add Code", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (_) => const PairChildDialog(),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: caretakerProvider.linkedChildren.length,
                    separatorBuilder: (context, index) => const SizedBox(width: 8),
                    itemBuilder: (ctx, idx) {
                      final child = caretakerProvider.linkedChildren[idx];
                      final isSelected = caretakerProvider.activeChild?.id == child.id;
                      return ChoiceChip(
                        selected: isSelected,
                        onSelected: (_) => caretakerProvider.switchActiveChild(child.id),
                        selectedColor: const Color(0xFF38BDF8),
                        backgroundColor: const Color(0xFF131B2E),
                        side: BorderSide(
                          color: isSelected ? const Color(0xFF38BDF8) : Colors.white24,
                        ),
                        avatar: Icon(
                          Icons.circle,
                          size: 10,
                          color: child.isSafe ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                        ),
                        label: Text(
                          "${child.name} (${child.batteryLevel}%)",
                          style: TextStyle(
                            color: isSelected ? Colors.black : Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ] else ...[
                // Empty state to guide parent to enter pairing code
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131B2E),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.qr_code_2_rounded, color: Color(0xFF38BDF8), size: 24),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Pair with Child / Ward",
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            SizedBox(height: 2),
                            Text(
                              "Enter pairing code from your child's app",
                              style: TextStyle(color: Colors.white60, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF38BDF8),
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (_) => const PairChildDialog(),
                          );
                        },
                        child: const Text("Enter Code", style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Twilio Automated Cloud SMS & Voice Call Dispatch Hub Card
              _buildTwilioEmergencyCard(context, caretakerProvider),

              const SizedBox(height: 20),

              // LIVE WEARABLE SENSOR VITALS & TELEMETRY
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "LIVE WEARABLE TELEMETRY (ESP32)",
                    style: TextStyle(
                      color: Color(0xFF38BDF8),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                  StreamBuilder<IoTTelemetry>(
                    stream: IoTSensorService().telemetryStream,
                    initialData: IoTSensorService().currentTelemetry,
                    builder: (context, snapshot) {
                      final stat = snapshot.data?.status ?? DeviceSafetyStatus.normal;
                      return StatusBadge(status: stat);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              StreamBuilder<IoTTelemetry>(
                stream: IoTSensorService().telemetryStream,
                initialData: IoTSensorService().currentTelemetry,
                builder: (context, snapshot) {
                  final telem = snapshot.data ?? IoTSensorService().currentTelemetry;
                  return TelemetryGrid(telemetry: telem);
                },
              ),

              const SizedBox(height: 20),

              // Filter Tabs Row
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildFilterTab("ALL", "All (${caretakerProvider.incidents.length})"),
                    const SizedBox(width: 8),
                    _buildFilterTab(
                      "URGENT",
                      "Urgent (${caretakerProvider.incidents.where((i) => i.status == 'URGENT').length})",
                    ),
                    const SizedBox(width: 8),
                    _buildFilterTab(
                      "RESOLVED",
                      "Resolved (${caretakerProvider.incidents.where((i) => i.status != 'URGENT').length})",
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Activity Log Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "ACTIVITY LOG & SNAPSHOTS",
                    style: TextStyle(
                      color: Color(0xFF38BDF8),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                  Text(
                    "${filteredIncidents.length} shown",
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              if (caretakerProvider.isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40.0),
                  child: Center(child: CircularProgressIndicator(color: Color(0xFF38BDF8))),
                )
              else if (filteredIncidents.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131B2E),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.shield_outlined, size: 48, color: Color(0xFF10B981)),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          "No Fall Incidents",
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          "Monitored user is moving safely and normally.",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white54, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filteredIncidents.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 10),
                  itemBuilder: (ctx, idx) {
                    final incident = filteredIncidents[idx];
                    return _buildModernIncidentCard(context, caretakerProvider, incident);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterTab(String filterKey, String label) {
    final isSelected = _selectedFilter == filterKey;
    return InkWell(
      onTap: () => setState(() => _selectedFilter = filterKey),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF38BDF8) : const Color(0xFF131B2E),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF38BDF8) : Colors.white12,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.black : Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required Color statusColor,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF131B2E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Icon(icon, color: statusColor, size: 18),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildUrgentBanner(BuildContext context, CaretakerProvider provider, Incident incident) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF7F1D1D),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEF4444), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFEF4444).withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.white, size: 24),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  "CRITICAL FALL DETECTED",
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            "${incident.userName} triggered a ${incident.accelMagnitude.toStringAsFixed(1)}G fall impact.",
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF7F1D1D),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => IncidentDetailScreen(incident: incident)),
                    );
                  },
                  icon: const Icon(Icons.remove_red_eye_outlined, size: 18),
                  label: const Text("VIEW DETAILS", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 40,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black45,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => provider.callBlindUser(),
                  child: const Icon(Icons.phone, size: 18),
                ),
              )
            ],
          )
        ],
      ),
    );
  }

  Widget _buildModernIncidentCard(BuildContext context, CaretakerProvider provider, Incident incident) {
    final String timeAgo = DateFormat('hh:mm a â€¢ MMM d').format(incident.timestamp);
    final String? firstSnapshot = incident.snapshots.isNotEmpty ? incident.snapshots.first : null;
    final isUrgent = incident.status == 'URGENT';

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => IncidentDetailScreen(incident: incident)),
        );
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF131B2E),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isUrgent ? const Color(0xFFEF4444).withValues(alpha: 0.5) : Colors.white10,
          ),
        ),
        child: Row(
          children: [
            // Thumbnail
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 64,
                height: 64,
                color: const Color(0xFF090D16),
                child: firstSnapshot != null
                    ? Image.network(
                        _formatUrl(provider.settings.backendUrl, firstSnapshot),
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image, color: Colors.white24),
                      )
                    : const Icon(Icons.shield_outlined, color: Colors.white24, size: 28),
              ),
            ),
            const SizedBox(width: 12),

            // Incident Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          incident.userName,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: isUrgent
                              ? const Color(0xFFEF4444).withValues(alpha: 0.15)
                              : const Color(0xFF10B981).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          incident.status,
                          style: TextStyle(
                            color: isUrgent ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Impact: ${incident.accelMagnitude.toStringAsFixed(1)}G â€¢ $timeAgo",
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    incident.notes.isNotEmpty ? incident.notes : "No additional sensor notes",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 6),
            const Icon(Icons.chevron_right, color: Colors.white38, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildTwilioEmergencyCard(BuildContext context, CaretakerProvider provider) {
    final phone = provider.settings.caretakerPhone.isNotEmpty ? provider.settings.caretakerPhone : 'Not configured';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF131B2E),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF22F46).withValues(alpha: 0.35), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF22F46).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const FaIcon(FontAwesomeIcons.towerBroadcast, color: Color(0xFFF22F46), size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          "TWILIO CLOUD DISPATCH",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            "LIVE",
                            style: TextStyle(color: Color(0xFF10B981), fontSize: 9, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "Automated Voice Call & SMS Alerts • $phone",
                      style: const TextStyle(color: Colors.white60, fontSize: 11),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFF22F46),
                  side: const BorderSide(color: Color(0xFFF22F46)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.tune_rounded, size: 14),
                label: const Text("Console", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                onPressed: () {
                  TwilioCloudDialog.show(
                    context,
                    backendUrl: provider.settings.backendUrl,
                    caretakerPhone: provider.settings.caretakerPhone,
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
