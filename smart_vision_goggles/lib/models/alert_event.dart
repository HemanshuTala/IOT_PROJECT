import 'dart:convert';

enum AlertType {
  fall,
  sos,
  highImpact,
  offlineWarning,
  batteryCritical,
}

enum AlertSeverity {
  critical, // Fall, SOS
  warning, // High impact, Battery < 10%
  info, // Reconnected
}

class AlertEvent {
  final String id;
  final String childCode;
  final String childName;
  final AlertType type;
  final AlertSeverity severity;
  final DateTime timestamp;
  final String message;
  final String location;
  final bool isAcknowledged;
  final String? acknowledgedBy;
  final DateTime? acknowledgedAt;
  final double? impactForceG; // e.g. 3.4g impact for fall

  AlertEvent({
    required this.id,
    required this.childCode,
    required this.childName,
    required this.type,
    required this.severity,
    required this.timestamp,
    required this.message,
    this.location = 'Home (Bedroom)',
    this.isAcknowledged = false,
    this.acknowledgedBy,
    this.acknowledgedAt,
    this.impactForceG,
  });

  bool get isCritical => severity == AlertSeverity.critical;

  AlertEvent copyWith({
    String? id,
    String? childCode,
    String? childName,
    AlertType? type,
    AlertSeverity? severity,
    DateTime? timestamp,
    String? message,
    String? location,
    bool? isAcknowledged,
    String? acknowledgedBy,
    DateTime? acknowledgedAt,
    double? impactForceG,
  }) {
    return AlertEvent(
      id: id ?? this.id,
      childCode: childCode ?? this.childCode,
      childName: childName ?? this.childName,
      type: type ?? this.type,
      severity: severity ?? this.severity,
      timestamp: timestamp ?? this.timestamp,
      message: message ?? this.message,
      location: location ?? this.location,
      isAcknowledged: isAcknowledged ?? this.isAcknowledged,
      acknowledgedBy: acknowledgedBy ?? this.acknowledgedBy,
      acknowledgedAt: acknowledgedAt ?? this.acknowledgedAt,
      impactForceG: impactForceG ?? this.impactForceG,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'childCode': childCode,
      'childName': childName,
      'type': type.name,
      'severity': severity.name,
      'timestamp': timestamp.toIso8601String(),
      'message': message,
      'location': location,
      'isAcknowledged': isAcknowledged,
      'acknowledgedBy': acknowledgedBy,
      'acknowledgedAt': acknowledgedAt?.toIso8601String(),
      'impactForceG': impactForceG,
    };
  }

  factory AlertEvent.fromMap(Map<String, dynamic> map) {
    return AlertEvent(
      id: map['id'] ?? '',
      childCode: map['childCode'] ?? '',
      childName: map['childName'] ?? '',
      type: AlertType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => AlertType.fall,
      ),
      severity: AlertSeverity.values.firstWhere(
        (e) => e.name == map['severity'],
        orElse: () => AlertSeverity.critical,
      ),
      timestamp: map['timestamp'] != null
          ? DateTime.parse(map['timestamp'])
          : DateTime.now(),
      message: map['message'] ?? '',
      location: map['location'] ?? 'Home',
      isAcknowledged: map['isAcknowledged'] ?? false,
      acknowledgedBy: map['acknowledgedBy'],
      acknowledgedAt: map['acknowledgedAt'] != null
          ? DateTime.parse(map['acknowledgedAt'])
          : null,
      impactForceG: map['impactForceG']?.toDouble(),
    );
  }

  String toJson() => json.encode(toMap());

  factory AlertEvent.fromJson(String source) =>
      AlertEvent.fromMap(json.decode(source));
}
