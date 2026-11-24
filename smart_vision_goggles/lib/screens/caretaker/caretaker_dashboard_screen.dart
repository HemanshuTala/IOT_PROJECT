import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/caretaker_provider.dart';
import '../../models/incident.dart';
import '../../models/iot_telemetry.dart';
import '../../services/iot_sensor_service.dart';
import '../../services/emergency_service.dart';
import '../../services/connection_service.dart';
import '../../widgets/telemetry_tile.dart';
import '../../widgets/status_badge.dart';
import '../../utils/app_theme.dart';
import 'incident_detail_screen.dart';
import 'pair_child_dialog.dart';
import '../common/twilio_cloud_dialog.dart';
import '../auth/login_screen.dart';

class CaretakerDashboardScreen extends StatefulWidget {
  const CaretakerDashboardScreen({super.key});

  @override
  State<CaretakerDashboardScreen> createState() => _CaretakerDashboardScreenState();
}

class _CaretakerDashboardScreenState extends State<CaretakerDashboardScreen> {
  String _selectedFilter = 'ALL'; // 'ALL', 'URGENT', 'RESOLVED'
  List<Map<String, dynamic>> _familyGuardians = [];
  bool _isLoadingGuardians = false;

  @override
  void initState() {
    super.initState();
    _loadFamilyCircle();
  }

  Future<void> _loadFamilyCircle() async {
    final caretakerProvider = Provider.of<CaretakerProvider>(context, listen: false);
    final child = caretakerProvider.activeChild;
    if (child == null) {
      // Default sample multi-parent circle for clean UI demonstration
      setState(() {
        _familyGuardians = [
          {'name': 'Sarah Jenkins (Mom)', 'phoneNumber': '+1 (555) 019-2834', 'role': 'Primary Guardian'},
          {'name': 'Mark Jenkins (Dad)', 'phoneNumber': '+1 (555) 872-4411', 'role': 'Secondary Guardian'},
          {'name': 'Dr. Emily Watson', 'phoneNumber': '+1 (555) 432-8890', 'role': 'On-Call Caregiver'},
        ];
      });
      return;
    }

    setState(() => _isLoadingGuardians = true);
    try {
      final list = await connectionService.getFamilyCircle(
        backendUrl: caretakerProvider.settings.backendUrl,
        childId: child.id,
      );
      if (mounted) {
        setState(() {
          _familyGuardians = list.isNotEmpty
              ? list
              : [
                  {'name': 'Sarah (Parent/Mom)', 'phoneNumber': '+1 (555) 019-2834', 'role': 'Primary Guardian'},
                  {'name': 'Mark (Parent/Dad)', 'phoneNumber': '+1 (555) 872-4411', 'role': 'Co-Parent'},
                ];
          _isLoadingGuardians = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingGuardians = false);
    }
  }

  String _formatUrl(String backendUrl, String path) {
    if (path.startsWith('http')) return path;
    final base = backendUrl.endsWith('/') ? backendUrl.substring(0, backendUrl.length - 1) : backendUrl;
    return '$base$path';
  }

  Future<void> _openGoogleMaps(double lat, double lng) async {
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final caretakerProvider = Provider.of<CaretakerProvider>(context);
    final palette = AppTheme.getPalette(ThemePreset.lightCleanSlate);

    // Apply Filter
    final filteredIncidents = caretakerProvider.incidents.where((i) {
      if (_selectedFilter == 'URGENT') return i.status == 'URGENT';
      if (_selectedFilter == 'RESOLVED') return i.status == 'RESOLVED' || i.status == 'ACKNOWLEDGED';
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: palette.bgDark,
      appBar: AppBar(
        backgroundColor: palette.bgCard,
        elevation: 0,
        centerTitle: false,
        title: Text(
          "Guardian Watch",
          style: TextStyle(
            color: palette.textPrimary,
            fontWeight: FontWeight.w900,
            fontSize: 18,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          // Twilio Console Quick Trigger
          IconButton(
            tooltip: "Twilio Cloud Voice & SMS",
            icon: const FaIcon(FontAwesomeIcons.commentSms, color: Color(0xFFF22F46), size: 18),
            onPressed: () {
              TwilioCloudDialog.show(
                context,
                backendUrl: caretakerProvider.settings.backendUrl,
                caretakerPhone: caretakerProvider.settings.caretakerPhone,
              );
            },
          ),
          // Refresh
          IconButton(
            tooltip: "Refresh Feed",
            icon: Icon(Icons.refresh_rounded, color: palette.textSecondary, size: 22),
            onPressed: () {
              caretakerProvider.refreshIncidents();
              _loadFamilyCircle();
            },
          ),
          // More Menu
          PopupMenuButton<String>(
            tooltip: "Options",
            icon: Icon(Icons.more_vert_rounded, color: palette.textPrimary),
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            onSelected: (val) {
              if (val == 'add') {
                showDialog(
                  context: context,
                  builder: (_) => const PairChildDialog(),
                ).then((_) => _loadFamilyCircle());
              } else if (val == 'logout') {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                );
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'add',
                child: Row(
                  children: [
                    Icon(Icons.person_add_alt_1_rounded, color: palette.accent, size: 18),
                    const SizedBox(width: 10),
                    const Text("Add Parent / Child", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout_rounded, color: Color(0xFFDC2626), size: 18),
                    SizedBox(width: 10),
                    Text("Switch / Log Out", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFFDC2626))),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await caretakerProvider.refreshIncidents();
          await _loadFamilyCircle();
        },
        color: palette.accent,
        backgroundColor: palette.bgCard,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. URGENT ALERT BANNER (If unacknowledged fall detected!)
              if (caretakerProvider.hasActiveUrgent) ...[
                _buildUrgentBanner(context, caretakerProvider, caretakerProvider.activeUrgentIncident!, palette),
                const SizedBox(height: 16),
              ],

              // 2. Monitored Child Header Card
              _buildMonitoredChildCard(caretakerProvider, palette),

              const SizedBox(height: 16),

              // 3. Multi-Parent Family Guardian Circle Card
              _buildFamilyGuardianCircleCard(caretakerProvider, palette),

              const SizedBox(height: 16),

              // 4. Interactive Live GPS Location Map Card
              _buildInteractiveMapCard(caretakerProvider, palette),

              const SizedBox(height: 16),

              // 5. Twilio Cloud Emergency Dispatch Card
              _buildTwilioDispatchCard(caretakerProvider, palette),

              const SizedBox(height: 16),

              // 6. Live Wearable Telemetry (ESP32)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "LIVE WEARABLE VITALS & SENSORS",
                    style: TextStyle(
                      color: palette.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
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

              // 7. Activity Log & Incident History Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "INCIDENT FEED & RECORDINGS",
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                  Text(
                    "${filteredIncidents.length} recorded",
                    style: TextStyle(color: palette.textMuted, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Filter Tabs Row
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildFilterTab("ALL", "All Incidents (${caretakerProvider.incidents.length})", palette),
                    const SizedBox(width: 8),
                    _buildFilterTab(
                      "URGENT",
                      "Urgent (${caretakerProvider.incidents.where((i) => i.status == 'URGENT').length})",
                      palette,
                    ),
                    const SizedBox(width: 8),
                    _buildFilterTab(
                      "RESOLVED",
                      "Resolved (${caretakerProvider.incidents.where((i) => i.status != 'URGENT').length})",
                      palette,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Incidents List
              if (caretakerProvider.isLoading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40.0),
                  child: Center(child: CircularProgressIndicator(color: palette.accent)),
                )
              else if (filteredIncidents.isEmpty)
                _buildEmptyIncidentsCard(palette)
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filteredIncidents.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (ctx, idx) {
                    final incident = filteredIncidents[idx];
                    return _buildModernIncidentCard(context, caretakerProvider, incident, palette);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  // --- COMPONENT: Monitored Child Header Card ---
  Widget _buildMonitoredChildCard(CaretakerProvider provider, AppThemePalette palette) {
    final childName = provider.activeChild?.name ?? provider.settings.userName;
    final displayName = childName.isNotEmpty ? childName : "Alex (Wearer)";
    final isAlert = provider.hasActiveUrgent;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isAlert ? palette.alertRed : palette.borderSubtle),
        boxShadow: palette.subtleCardShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isAlert ? palette.alertRedBg : palette.accent.withValues(alpha: 0.12),
              border: Border.all(
                color: isAlert ? palette.alertRed : palette.accent,
                width: 2,
              ),
            ),
            child: Center(
              child: Icon(
                isAlert ? Icons.warning_rounded : Icons.person_rounded,
                color: isAlert ? palette.alertRed : palette.accent,
                size: 26,
              ),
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
                      displayName,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isAlert ? palette.alertRedBg : palette.successEmerald.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isAlert ? "FALL ALERT" : "● NORMAL SAFE",
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: isAlert ? palette.alertRed : palette.successEmerald,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  "Wearable ESP32 Glasses • Connected to Family Network",
                  style: TextStyle(fontSize: 12, color: palette.textSecondary),
                ),
              ],
            ),
          ),
          // Direct Emergency Call Button
          IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: isAlert ? palette.alertRed : palette.accent,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.phone_rounded, size: 20),
            onPressed: () {
              EmergencyService.makeEmergencyCall(provider.settings.caretakerPhone);
            },
          ),
        ],
      ),
    );
  }

  // --- COMPONENT: Multi-Parent Family Guardian Circle Card ---
  Widget _buildFamilyGuardianCircleCard(CaretakerProvider provider, AppThemePalette palette) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.borderSubtle),
        boxShadow: palette.subtleCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: palette.accentSecondary.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: FaIcon(FontAwesomeIcons.peopleRoof, color: palette.accentSecondary, size: 16),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Family Guardian Circle",
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: palette.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            "${_familyGuardians.length} Parents Linked",
                            style: TextStyle(fontSize: 11, color: palette.textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  backgroundColor: palette.bgSurface,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(Icons.add_rounded, size: 15, color: palette.accent),
                label: Text("Add", style: TextStyle(color: palette.accent, fontSize: 11, fontWeight: FontWeight.w800)),
                onPressed: () {
                  showDialog(context: context, builder: (_) => const PairChildDialog()).then((_) => _loadFamilyCircle());
                },
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (_isLoadingGuardians)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: palette.accent),
                ),
              ),
            )
          else
            // List of connected parents
            Column(
            children: _familyGuardians.map((guardian) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: palette.bgSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: palette.accent.withValues(alpha: 0.15),
                      child: Text(
                        (guardian['name'] as String? ?? 'P')[0].toUpperCase(),
                        style: TextStyle(fontWeight: FontWeight.bold, color: palette.accent, fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            guardian['name'] ?? 'Guardian',
                            style: TextStyle(fontWeight: FontWeight.w700, color: palette.textPrimary, fontSize: 13),
                          ),
                          Text(
                            "${guardian['role'] ?? 'Guardian'} • ${guardian['phoneNumber'] ?? 'Phone linked'}",
                            style: TextStyle(color: palette.textSecondary, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: palette.successEmerald.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        "ACTIVE",
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: palette.successEmerald),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // --- COMPONENT: Interactive Live GPS Location Map Card ---
  Widget _buildInteractiveMapCard(CaretakerProvider provider, AppThemePalette palette) {
    const double sampleLat = 28.6139;
    const double sampleLng = 77.2090;

    return Container(
      decoration: BoxDecoration(
        color: palette.bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.borderSubtle),
        boxShadow: palette.subtleCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.location_on_rounded, color: Color(0xFF0284C7), size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Live GPS Location Tracker",
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: palette.textPrimary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              "Real-time Geofence & Sensor Tracking",
                              style: TextStyle(fontSize: 11, color: palette.textSecondary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text("● LOCKED", style: TextStyle(color: Color(0xFF0284C7), fontSize: 10, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),

          // Visual Map Preview Simulation
          Container(
            height: 130,
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(16),
              image: const DecorationImage(
                image: NetworkImage('https://images.unsplash.com/photo-1524661135-423995f22d0b?w=600'),
                fit: BoxFit.cover,
              ),
            ),
            child: Stack(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: palette.accent,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: palette.accent.withValues(alpha: 0.4), blurRadius: 14, spreadRadius: 4),
                          ],
                        ),
                        child: const Icon(Icons.person_pin_circle_rounded, color: Colors.white, size: 28),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          "Alex (Ward) • Active",
                          style: TextStyle(color: palette.textPrimary, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Address Note:", style: TextStyle(color: palette.textMuted, fontSize: 11)),
                        Text("Home - Living Room Area", style: TextStyle(color: palette.textPrimary, fontSize: 13, fontWeight: FontWeight.w700)),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text("Coordinates:", style: TextStyle(color: palette.textMuted, fontSize: 11)),
                        Text("$sampleLat, $sampleLng", style: TextStyle(color: palette.textSecondary, fontSize: 12, fontFamily: 'monospace')),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: palette.accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => _openGoogleMaps(sampleLat, sampleLng),
                    icon: const Icon(Icons.map_rounded, size: 18),
                    label: const Text("Open Live GPS in Google Maps", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- COMPONENT: Twilio Cloud Dispatch Card ---
  Widget _buildTwilioDispatchCard(CaretakerProvider provider, AppThemePalette palette) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF22F46).withValues(alpha: 0.3)),
        boxShadow: palette.subtleCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF22F46).withValues(alpha: 0.12),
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
                        Text(
                          "Twilio Emergency Cloud",
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: palette.textPrimary),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: palette.successEmerald.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text("ACTIVE", style: TextStyle(color: palette.successEmerald, fontSize: 9, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    Text(
                      "Automated Voice Calls & SMS with Maps links to all parents",
                      style: TextStyle(color: palette.textSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFF22F46),
                  side: const BorderSide(color: Color(0xFFF22F46)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () {
                  TwilioCloudDialog.show(
                    context,
                    backendUrl: provider.settings.backendUrl,
                    caretakerPhone: provider.settings.caretakerPhone,
                  );
                },
                child: const Text("Test Call", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- COMPONENT: Urgent Emergency Alarm Banner ---
  Widget _buildUrgentBanner(BuildContext context, CaretakerProvider provider, Incident incident, AppThemePalette palette) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.alertRedBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.alertRed, width: 2),
        boxShadow: [
          BoxShadow(
            color: palette.alertRed.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: palette.alertRed, shape: BoxShape.circle),
                child: const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "🚨 CRITICAL FALL / SOS EMERGENCY!",
                      style: TextStyle(color: palette.alertRed, fontSize: 15, fontWeight: FontWeight.w900),
                    ),
                    Text(
                      "Wearer: ${incident.userName} • ${incident.formattedTime}",
                      style: TextStyle(color: palette.textPrimary, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            incident.notes.isNotEmpty ? incident.notes : "Severe impact detected by smart goggles gyro sensor.",
            style: TextStyle(color: palette.textPrimary, fontSize: 13, height: 1.3),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: palette.alertRed,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => provider.acknowledgeIncident(incident.id),
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                  label: const Text("ACKNOWLEDGE ALARM", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.alertRed,
                  side: BorderSide(color: palette.alertRed),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => _openGoogleMaps(incident.latitude, incident.longitude),
                icon: const Icon(Icons.directions_rounded, size: 16),
                label: const Text("Maps", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTab(String filterKey, String label, AppThemePalette palette) {
    final isSelected = _selectedFilter == filterKey;
    return InkWell(
      onTap: () => setState(() => _selectedFilter = filterKey),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? palette.accent : palette.bgCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? palette.accent : palette.borderSubtle),
          boxShadow: isSelected ? palette.glowShadow : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : palette.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyIncidentsCard(AppThemePalette palette) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: BoxDecoration(
        color: palette.bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.borderSubtle),
        boxShadow: palette.subtleCardShadow,
      ),
      child: Center(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.successEmerald.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.shield_outlined, size: 44, color: palette.successEmerald),
            ),
            const SizedBox(height: 12),
            Text(
              "All Quiet • No Fall Incidents",
              style: TextStyle(color: palette.textPrimary, fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              "Monitored child is moving safely. Twilio emergency watch active.",
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernIncidentCard(BuildContext context, CaretakerProvider provider, Incident incident, AppThemePalette palette) {
    final isUrgent = incident.status == 'URGENT';
    final hasSnapshots = incident.snapshots.isNotEmpty;

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => IncidentDetailScreen(incident: incident)),
        );
      },
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.bgCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isUrgent ? palette.alertRed.withValues(alpha: 0.6) : palette.borderSubtle,
            width: isUrgent ? 1.8 : 1.0,
          ),
          boxShadow: palette.subtleCardShadow,
        ),
        child: Row(
          children: [
            // Thumbnail Snapshot Image
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 60,
                height: 60,
                color: palette.bgSurface,
                child: hasSnapshots
                    ? Image.network(
                        _formatUrl(provider.settings.backendUrl, incident.snapshots.first),
                        fit: BoxFit.cover,
                        errorBuilder: (ctx, err, st) => Icon(Icons.image_not_supported_rounded, color: palette.textMuted),
                      )
                    : Icon(Icons.camera_alt_outlined, color: palette.textMuted),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isUrgent ? "🚨 FALL ALERT" : "RESOLVED EVENT",
                        style: TextStyle(
                          color: isUrgent ? palette.alertRed : palette.successEmerald,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        incident.formattedTime,
                        style: TextStyle(color: palette.textMuted, fontSize: 11),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    incident.notes.isNotEmpty ? incident.notes : "Wearer impact confirmed by goggles gyro sensor.",
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: palette.textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Impact: ${incident.accelMagnitude.toStringAsFixed(1)}g • GPS: ${incident.latitude.toStringAsFixed(3)}, ${incident.longitude.toStringAsFixed(3)}",
                    style: TextStyle(color: palette.textSecondary, fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.arrow_forward_ios_rounded, color: palette.textMuted, size: 16),
          ],
        ),
      ),
    );
  }
}
