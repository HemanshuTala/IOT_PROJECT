import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/caretaker_provider.dart';
import '../../models/incident.dart';
import 'incident_detail_screen.dart';
import 'pair_child_dialog.dart';
import '../blind_person/iot_settings_dialog.dart';
import '../../utils/app_theme.dart';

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

    final activeChild = caretakerProvider.activeChild;

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppTheme.cyanAccent, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.cyanAccent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.shield_rounded, color: AppTheme.cyanAccent, size: 20),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "CARETAKER GUARDIAN",
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    fontSize: 15,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  "Live Telemetry & Fall Alerts",
                  style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: "Link New Child",
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppTheme.cyanAccent.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.person_add_alt_1_rounded, color: AppTheme.cyanAccent, size: 20),
            ),
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) => const PairChildDialog(),
              );
            },
          ),
          IconButton(
            tooltip: "Refresh Incidents",
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
            ),
            onPressed: () => caretakerProvider.refreshIncidents(),
          ),
          IconButton(
            tooltip: "Settings",
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.tune_rounded, color: Colors.white, size: 20),
            ),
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
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await caretakerProvider.refreshLinkedChildren();
          await caretakerProvider.refreshIncidents();
        },
        color: AppTheme.cyanAccent,
        backgroundColor: AppTheme.bgCard,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // PARENT-CHILD LINK RIBBON / SELECTOR
              _buildChildSelectorRibbon(context, caretakerProvider),

              const SizedBox(height: 14),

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
                      value: activeChild?.name ??
                          (caretakerProvider.settings.userName.isNotEmpty
                              ? caretakerProvider.settings.userName
                              : "User"),
                      subtitle: caretakerProvider.hasActiveUrgent ? "🚨 FALL ALERT" : "● SAFE & ACTIVE",
                      statusColor: caretakerProvider.hasActiveUrgent
                          ? AppTheme.roseAlert
                          : AppTheme.emeraldAccent,
                      icon: Icons.person_rounded,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricCard(
                      title: "INCIDENT HISTORY",
                      value: "${caretakerProvider.incidents.length}",
                      subtitle: "Synced to MongoDB",
                      statusColor: AppTheme.cyanAccent,
                      icon: Icons.history_rounded,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Filter Tabs Row
              Row(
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

              const SizedBox(height: 16),

              // Recent Incidents Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "ACTIVITY LOG & SNAPSHOTS",
                    style: TextStyle(
                      color: AppTheme.cyanAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                  Text(
                    "${filteredIncidents.length} shown",
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (caretakerProvider.isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 50.0),
                  child: Center(
                    child: CircularProgressIndicator(color: AppTheme.cyanAccent),
                  ),
                )
              else if (filteredIncidents.isEmpty)
                _buildEmptyState()
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filteredIncidents.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (ctx, idx) {
                    final incident = filteredIncidents[idx];
                    return _buildIncidentCard(context, caretakerProvider, incident);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChildSelectorRibbon(BuildContext context, CaretakerProvider provider) {
    if (provider.linkedChildren.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.cyanAccent.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.cyanAccent.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.link_rounded, color: AppTheme.cyanAccent, size: 20),
                const SizedBox(width: 8),
                Text(
                  "No ward paired yet",
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.cyanAccent,
                foregroundColor: const Color(0xFF0A0E17),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 0,
              ),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => const PairChildDialog(),
                );
              },
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text(
                "PAIR WITH CODE",
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ...provider.linkedChildren.map((child) {
            final isSelected = provider.activeChild?.id == child.id;
            return GestureDetector(
              onTap: () => provider.switchActiveChild(child.id),
              child: Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? AppTheme.cyanAccent.withValues(alpha: 0.2) : AppTheme.bgCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected ? AppTheme.cyanAccent : AppTheme.borderSubtle,
                    width: isSelected ? 1.5 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: child.isSafe ? AppTheme.emeraldAccent : AppTheme.roseAlert,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      child.name,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.white70,
                        fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          GestureDetector(
            onTap: () {
              showDialog(
                context: context,
                builder: (_) => const PairChildDialog(),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.bgCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: const Row(
                children: [
                  Icon(Icons.add_rounded, size: 16, color: AppTheme.cyanAccent),
                  SizedBox(width: 4),
                  Text(
                    "Link Another",
                    style: TextStyle(color: AppTheme.cyanAccent, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTab(String key, String label) {
    final isSelected = _selectedFilter == key;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.cyanAccent : AppTheme.bgCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppTheme.cyanAccent : AppTheme.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? const Color(0xFF0A0E17) : Colors.white70,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildUrgentBanner(BuildContext context, CaretakerProvider provider, Incident incident) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFDC2626), Color(0xFF991B1B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppTheme.roseAlert.withValues(alpha: 0.4),
            blurRadius: 20,
            offset: const Offset(0, 8),
          )
        ],
        border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 1.5),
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
                  color: Colors.white.withValues(alpha: 0.2),
                ),
                child: const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "🚨 CRITICAL FALL DETECTED!",
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                    Text(
                      "Immediate attention required",
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            "${incident.userName} triggered an impact of ${incident.accelMagnitude.toStringAsFixed(2)}G.",
            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF991B1B),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: 4,
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => IncidentDetailScreen(incident: incident)),
                    );
                  },
                  icon: const Icon(Icons.remove_red_eye_rounded, size: 20),
                  label: const Text(
                    "VIEW PHOTOS & GPS",
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 44,
                width: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () => provider.callBlindUser(),
                  child: const Icon(Icons.phone_rounded, size: 20),
                ),
              )
            ],
          )
        ],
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: statusColor, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              color: statusColor,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Center(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.emeraldAccent.withValues(alpha: 0.1),
              ),
              child: const Icon(Icons.shield_outlined, size: 54, color: AppTheme.emeraldAccent),
            ),
            const SizedBox(height: 16),
            const Text(
              "No incidents detected",
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17),
            ),
            const SizedBox(height: 6),
            Text(
              "All monitored parameters are normal. The user is safe.",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIncidentCard(BuildContext context, CaretakerProvider provider, Incident incident) {
    final String timeAgo = DateFormat('hh:mm a • MMM d').format(incident.timestamp);
    final String? firstSnapshot = incident.snapshots.isNotEmpty ? incident.snapshots.first : null;
    final isUrgent = incident.status == 'URGENT';
    final isResolved = incident.status == 'RESOLVED';

    final Color badgeColor = isUrgent
        ? AppTheme.roseAlert
        : (isResolved ? AppTheme.emeraldAccent : AppTheme.amberAccent);

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => IncidentDetailScreen(incident: incident)),
        );
      },
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.bgCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isUrgent ? AppTheme.roseAlert.withValues(alpha: 0.6) : AppTheme.borderSubtle,
            width: isUrgent ? 1.5 : 1.0,
          ),
          boxShadow: isUrgent
              ? [
                  BoxShadow(
                    color: AppTheme.roseAlert.withValues(alpha: 0.2),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  )
                ]
              : null,
        ),
        child: Row(
          children: [
            // Thumbnail with count badge
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 76,
                height: 76,
                color: const Color(0xFF0F172A),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (firstSnapshot != null)
                      Image.network(
                        _formatUrl(provider.settings.backendUrl, firstSnapshot),
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => const Center(
                          child: Icon(Icons.broken_image_rounded, color: Colors.white24, size: 28),
                        ),
                      )
                    else
                      const Center(
                        child: Icon(Icons.camera_alt_outlined, color: Colors.white24, size: 28),
                      ),
                    if (incident.snapshots.length > 1)
                      Positioned(
                        bottom: 4,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.75),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            "+${incident.snapshots.length - 1}",
                            style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                          ),
                        ),
                      )
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),

            // Incident Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          incident.userName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          incident.status,
                          style: TextStyle(
                            color: badgeColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      )
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.amberAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          "${incident.accelMagnitude.toStringAsFixed(2)}G Force",
                          style: const TextStyle(
                            color: AppTheme.amberAccent,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          timeAgo,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    incident.notes.isNotEmpty ? incident.notes : "Fall event triggered by IoT sensors",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 11),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, color: Colors.white.withValues(alpha: 0.3), size: 22),
          ],
        ),
      ),
    );
  }
}
