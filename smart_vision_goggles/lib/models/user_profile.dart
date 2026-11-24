class UserProfile {
  final String id;
  final String name;
  final String? email;
  final String phoneNumber;
  final String role; // 'caretaker' or 'blind_user'
  final String? pairingCode;
  final DateTime? pairingCodeExpires;
  final List<LinkedUser> linkedChildren;
  final List<LinkedUser> linkedCaretakers;
  final String? activeChildId;

  UserProfile({
    required this.id,
    required this.name,
    this.email,
    required this.phoneNumber,
    required this.role,
    this.pairingCode,
    this.pairingCodeExpires,
    this.linkedChildren = const [],
    this.linkedCaretakers = const [],
    this.activeChildId,
  });

  bool get isCaretaker => role == 'caretaker';
  bool get isBlindUser => role == 'blind_user';

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    var rawChildren = json['linkedChildren'];
    var rawCaretakers = json['linkedCaretakers'];

    List<LinkedUser> childrenList = [];
    if (rawChildren is List) {
      childrenList = rawChildren.map((item) {
        if (item is Map<String, dynamic>) {
          return LinkedUser.fromJson(item);
        } else if (item is String) {
          return LinkedUser(id: item, name: 'Child');
        }
        return LinkedUser(id: item.toString(), name: 'Child');
      }).toList();
    }

    List<LinkedUser> caretakersList = [];
    if (rawCaretakers is List) {
      caretakersList = rawCaretakers.map((item) {
        if (item is Map<String, dynamic>) {
          return LinkedUser.fromJson(item);
        } else if (item is String) {
          return LinkedUser(id: item, name: 'Caretaker');
        }
        return LinkedUser(id: item.toString(), name: 'Caretaker');
      }).toList();
    }

    return UserProfile(
      id: json['id'] ?? json['_id'] ?? '',
      name: json['name'] ?? 'User',
      email: json['email'],
      phoneNumber: json['phoneNumber'] ?? '',
      role: json['role'] ?? 'blind_user',
      pairingCode: json['pairingCode'],
      pairingCodeExpires: json['pairingCodeExpires'] != null
          ? DateTime.tryParse(json['pairingCodeExpires'])
          : null,
      linkedChildren: childrenList,
      linkedCaretakers: caretakersList,
      activeChildId: json['activeChildId']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phoneNumber': phoneNumber,
      'role': role,
      'pairingCode': pairingCode,
      'pairingCodeExpires': pairingCodeExpires?.toIso8601String(),
      'activeChildId': activeChildId,
    };
  }
}

class LinkedUser {
  final String id;
  final String name;
  final String phoneNumber;
  final double latitude;
  final double longitude;
  final int batteryLevel;
  final bool isSafe;

  LinkedUser({
    required this.id,
    required this.name,
    this.phoneNumber = '',
    this.latitude = 28.6139,
    this.longitude = 77.2090,
    this.batteryLevel = 85,
    this.isSafe = true,
  });

  factory LinkedUser.fromJson(Map<String, dynamic> json) {
    final loc = json['lastKnownLocation'] as Map<String, dynamic>?;
    return LinkedUser(
      id: json['id'] ?? json['_id'] ?? '',
      name: json['name'] ?? 'Ward',
      phoneNumber: json['phoneNumber'] ?? '',
      latitude: (loc?['latitude'] as num?)?.toDouble() ?? 28.6139,
      longitude: (loc?['longitude'] as num?)?.toDouble() ?? 77.2090,
      batteryLevel: (loc?['batteryLevel'] as num?)?.toInt() ?? 85,
      isSafe: json['isSafe'] ?? (json['activeUrgent'] == 0 || json['activeUrgent'] == null),
    );
  }
}
