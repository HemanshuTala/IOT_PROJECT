class Incident {
  final String id;
  final String userName;
  final String userId;
  final DateTime timestamp;
  final double latitude;
  final double longitude;
  final String googleMapsUrl;
  final double accelMagnitude;
  final double gyroPitch;
  final double gyroRoll;
  final List<String> snapshots;
  final String notes;
  final String status;

  Incident({
    required this.id,
    required this.userName,
    required this.userId,
    required this.timestamp,
    required this.latitude,
    required this.longitude,
    required this.googleMapsUrl,
    required this.accelMagnitude,
    required this.gyroPitch,
    required this.gyroRoll,
    required this.snapshots,
    required this.notes,
    required this.status,
  });

  factory Incident.fromJson(Map<String, dynamic> json) {
    return Incident(
      id: json['incidentId'] ?? json['id'] ?? json['_id'] ?? 'unknown',
      userName: json['userName'] ?? json['user_name'] ?? 'Blind Person',
      userId: json['userId'] ?? json['user_id'] ?? 'user_001',
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString()) ?? DateTime.now()
          : DateTime.now(),
      latitude: (json['latitude'] as num?)?.toDouble() ?? 28.6139,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 77.2090,
      googleMapsUrl: json['googleMapsUrl'] ??
          json['google_maps_url'] ??
          'https://www.google.com/maps/search/?api=1&query=${json['latitude'] ?? 28.6139},${json['longitude'] ?? 77.2090}',
      accelMagnitude: (json['accelMagnitude'] ?? json['accel_magnitude'] as num?)?.toDouble() ?? 0.0,
      gyroPitch: (json['gyroPitch'] ?? json['gyro_pitch'] as num?)?.toDouble() ?? 0.0,
      gyroRoll: (json['gyroRoll'] ?? json['gyro_roll'] as num?)?.toDouble() ?? 0.0,
      snapshots: (json['snapshots'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      notes: json['notes'] ?? 'Fall impact detected.',
      status: json['status'] ?? 'URGENT',
    );
  }

  String get formattedTime {
    final hour = timestamp.hour.toString().padLeft(2, '0');
    final minute = timestamp.minute.toString().padLeft(2, '0');
    final second = timestamp.second.toString().padLeft(2, '0');
    return '$hour:$minute:$second';
  }

  Map<String, dynamic> toJson() {
    return {
      'incidentId': id,
      'userName': userName,
      'userId': userId,
      'timestamp': timestamp.toIso8601String(),
      'latitude': latitude,
      'longitude': longitude,
      'googleMapsUrl': googleMapsUrl,
      'accelMagnitude': accelMagnitude,
      'gyroPitch': gyroPitch,
      'gyroRoll': gyroRoll,
      'snapshots': snapshots,
      'notes': notes,
      'status': status,
    };
  }
}
