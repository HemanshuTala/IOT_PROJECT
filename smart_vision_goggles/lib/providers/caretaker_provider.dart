import 'dart:async';
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/incident.dart';
import '../services/emergency_service.dart';

class CaretakerProvider extends ChangeNotifier {
  AppSettings settings = AppSettings();
  List<Incident> incidents = [];
  bool isLoading = false;
  Incident? activeUrgentIncident;
  Timer? _syncTimer;

  bool get hasActiveUrgent => activeUrgentIncident != null;

  Future<void> init() async {
    settings = await AppSettings.load();
    await refreshIncidents();

    // Start background sync every 5 seconds to catch new fall alerts
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(seconds: 5), (_) => refreshIncidents(silent: true));
  }

  Future<void> refreshIncidents({bool silent = false}) async {
    if (!silent) {
      isLoading = true;
      notifyListeners();
    }

    try {
      final service = EmergencyService(backendUrl: settings.backendUrl);
      final list = await service.fetchIncidents();
      incidents = list;

      // Find if any incident is URGENT
      final urgent = list.firstWhere(
        (inc) => inc.status == 'URGENT',
        orElse: () => Incident(
          id: '',
          userName: '',
          userId: '',
          timestamp: DateTime.now(),
          latitude: 0,
          longitude: 0,
          googleMapsUrl: '',
          accelMagnitude: 0,
          gyroPitch: 0,
          gyroRoll: 0,
          snapshots: [],
          notes: '',
          status: '',
        ),
      );

      if (urgent.id.isNotEmpty) {
        activeUrgentIncident = urgent;
      } else {
        activeUrgentIncident = null;
      }
    } catch (e) {
      print("Caretaker sync error: $e");
    } finally {
      if (!silent) {
        isLoading = false;
      }
      notifyListeners();
    }
  }

  Future<void> acknowledgeIncident(String incidentId) async {
    final service = EmergencyService(backendUrl: settings.backendUrl);
    final success = await service.updateIncidentStatus(incidentId, 'ACKNOWLEDGED');
    if (success) {
      if (activeUrgentIncident?.id == incidentId) {
        activeUrgentIncident = null;
      }
      await refreshIncidents();
    }
  }

  Future<void> resolveIncident(String incidentId) async {
    final service = EmergencyService(backendUrl: settings.backendUrl);
    final success = await service.updateIncidentStatus(incidentId, 'RESOLVED');
    if (success) {
      if (activeUrgentIncident?.id == incidentId) {
        activeUrgentIncident = null;
      }
      await refreshIncidents();
    }
  }

  Future<void> callBlindUser() async {
    if (settings.blindPersonPhone.isNotEmpty) {
      await EmergencyService.makeEmergencyCall(settings.blindPersonPhone);
    }
  }

  Future<void> sendSmsToBlindUser(String message) async {
    if (settings.blindPersonPhone.isNotEmpty) {
      await EmergencyService.sendEmergencySms(
        phoneNumber: settings.blindPersonPhone,
        userName: settings.userName,
        latitude: activeUrgentIncident?.latitude ?? 28.6139,
        longitude: activeUrgentIncident?.longitude ?? 77.2090,
      );
    }
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }
}
