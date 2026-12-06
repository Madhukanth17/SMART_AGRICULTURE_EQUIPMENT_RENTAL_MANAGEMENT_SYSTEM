import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String phone;
  final String fullName;
  final String role; // 'Farmer' or 'Equipment Owner'
  final String password;
  final DateTime createdAt;
  final String profileImageUrl;
  final String location;
  final double? latitude;
  final double? longitude;
  final String whatsappApiKey;

  UserModel({
    required this.phone,
    required this.fullName,
    required this.role,
    required this.password,
    required this.createdAt,
    this.profileImageUrl = '',
    this.location = '',
    this.latitude,
    this.longitude,
    this.whatsappApiKey = '',
  });

  bool get isFarmer => role == 'Farmer';
  bool get isOwner => role == 'Equipment Owner';

  Map<String, dynamic> toMap() {
    return {
      'phone': phone,
      'fullName': fullName,
      'role': role,
      'password': password,
      'createdAt': Timestamp.fromDate(createdAt),
      'profileImageUrl': profileImageUrl,
      'location': location,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (whatsappApiKey.isNotEmpty) 'whatsappApiKey': whatsappApiKey,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    DateTime parsedDate = DateTime.now();
    if (map['createdAt'] != null) {
      if (map['createdAt'] is Timestamp) {
        parsedDate = (map['createdAt'] as Timestamp).toDate();
      } else if (map['createdAt'] is String) {
        parsedDate = DateTime.tryParse(map['createdAt']) ?? DateTime.now();
      }
    }

    return UserModel(
      phone: docId ?? map['phone'] ?? '',
      fullName: map['fullName'] ?? '',
      role: map['role'] ?? 'Farmer',
      password: map['password'] ?? '',
      createdAt: parsedDate,
      profileImageUrl: map['profileImageUrl'] ?? '',
      location: map['location'] ?? '',
      latitude: (map['latitude'] is num) ? (map['latitude'] as num).toDouble() : null,
      longitude: (map['longitude'] is num) ? (map['longitude'] as num).toDouble() : null,
      whatsappApiKey: map['whatsappApiKey'] ?? '',
    );
  }

  factory UserModel.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return UserModel.fromMap(data, docId: doc.id);
  }

  UserModel copyWith({
    String? phone,
    String? fullName,
    String? role,
    String? password,
    DateTime? createdAt,
    String? profileImageUrl,
    String? location,
    double? latitude,
    double? longitude,
    String? whatsappApiKey,
  }) {
    return UserModel(
      phone: phone ?? this.phone,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      password: password ?? this.password,
      createdAt: createdAt ?? this.createdAt,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      location: location ?? this.location,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      whatsappApiKey: whatsappApiKey ?? this.whatsappApiKey,
    );
  }
}
