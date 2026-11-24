import 'dart:async';
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/incident.dart';
import '../models/user_profile.dart';
import '../services/emergency_service.dart';
import '../services/auth_service.dart';
import '../services/connection_service.dart';

class CaretakerProvider extends ChangeNotifier {
  AppSettings settings = AppSettings();
  List<Incident> incidents = [];
  bool isLoading = false;
  Incident? activeUrgentIncident;
  Timer? _syncTimer;

  UserProfile? currentUser;
  List<LinkedUser> linkedChildren = [];
  LinkedUser? activeChild;

  bool get hasActiveUrgent => activeUrgentIncident != null;

  Future<void> init() async {
    settings = await AppSettings.load();
    currentUser = await authService.init(settings.backendUrl);

    await refreshLinkedChildren();
    await refreshIncidents();

    // Start background sync every 5 seconds to catch new fall alerts
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      refreshIncidents(silent: true);
    });
  }

  Future<void> refreshLinkedChildren() async {
    try {
      if (authService.token != null) {
        linkedChildren = await connectionService.getMyChildren(
          backendUrl: settings.backendUrl,
          token: authService.token!,
        );

        if (linkedChildren.isNotEmpty) {
          if (currentUser?.activeChildId != null) {
            activeChild = linkedChildren.firstWhere(
              (c) => c.id == currentUser!.activeChildId,
              orElse: () => linkedChildren.first,
            );
          } else {
            activeChild = linkedChildren.first;
          }
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> switchActiveChild(String childId) async {
    final found = linkedChildren.firstWhere((c) => c.id == childId, orElse: () => linkedChildren.first);
    activeChild = found;
    notifyListeners();

    if (authService.token != null) {
      await connectionService.selectActiveChild(
        backendUrl: settings.backendUrl,
        token: authService.token!,
        childId: childId,
      );
    }
    await refreshIncidents();
  }

  Future<LinkedUser> pairWithChildCode(String code) async {
    isLoading = true;
    notifyListeners();
    try {
      if (authService.token == null) {
        throw Exception('Please log in as a Caretaker first.');
      }
      final newChild = await connectionService.pairWithChild(
        backendUrl: settings.backendUrl,
        token: authService.token!,
        pairingCode: code,
      );

      await refreshLinkedChildren();
      activeChild = newChild;
      await refreshIncidents();
      return newChild;
    } finally {
      isLoading = false;
      notifyListeners();
    }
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
      debugPrint("Caretaker sync notice: $e");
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
    final phone = activeChild?.phoneNumber.isNotEmpty == true
        ? activeChild!.phoneNumber
        : settings.blindPersonPhone;
    if (phone.isNotEmpty) {
      await EmergencyService.makeEmergencyCall(phone);
    }
  }

  Future<void> sendSmsToBlindUser(String message) async {
    final phone = activeChild?.phoneNumber.isNotEmpty == true
        ? activeChild!.phoneNumber
        : settings.blindPersonPhone;
    if (phone.isNotEmpty) {
      await EmergencyService.sendEmergencySms(
        phoneNumber: phone,
        userName: activeChild?.name ?? settings.userName,
        latitude: activeUrgentIncident?.latitude ?? activeChild?.latitude ?? 28.6139,
        longitude: activeUrgentIncident?.longitude ?? activeChild?.longitude ?? 77.2090,
      );
    }
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }
}
