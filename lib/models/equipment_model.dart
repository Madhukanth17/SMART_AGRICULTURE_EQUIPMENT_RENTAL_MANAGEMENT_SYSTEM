import 'package:cloud_firestore/cloud_firestore.dart';

class EquipmentModel {
  final String id;
  final String name;
  final String type; // Tractor, Harvester, Rotavator, Cultivator, Seed Drill, Pesticide Sprayer, Water Pump, Thresher
  final double pricePerDay;
  final String description;
  final String imageUrl;
  final String ownerPhone;
  final String ownerName;
  final bool isAvailable;
  final String location;
  final double? latitude;
  final double? longitude;
  final DateTime createdAt;
  final double rating;
  final int totalBookings;
  final String fuelType;
  final String powerHp;

  EquipmentModel({
    required this.id,
    required this.name,
    required this.type,
    required this.pricePerDay,
    required this.description,
    required this.imageUrl,
    required this.ownerPhone,
    required this.ownerName,
    this.isAvailable = true,
    required this.location,
    this.latitude,
    this.longitude,
    required this.createdAt,
    this.rating = 4.8,
    this.totalBookings = 24,
    this.fuelType = 'Diesel',
    this.powerHp = '45 HP',
  });

  // Dedicated, verified agricultural machinery photos with exact matching machines:
  static const Map<String, String> defaultImages = {
    'Tractor':
        'https://upload.wikimedia.org/wikipedia/commons/3/33/Red_Massey_Ferguson_tractor_in_England.jpg',
    'Tractor2':
        'https://upload.wikimedia.org/wikipedia/commons/0/07/Tractor_in_field.jpg',
    'Harvester':
        'https://upload.wikimedia.org/wikipedia/commons/b/b7/Combine_harvester.jpg',
    'Rotavator':
        'https://upload.wikimedia.org/wikipedia/commons/b/b7/Rotary_tiller_compact.jpg',
    'Cultivator':
        'https://upload.wikimedia.org/wikipedia/commons/e/ec/Field_cultivator%2C_Ohio.jpg',
    'Seed Drill':
        'https://upload.wikimedia.org/wikipedia/commons/2/2c/Disc_Harrow_Seed_Drill.jpg',
    'Pesticide Sprayer':
        'https://upload.wikimedia.org/wikipedia/commons/d/df/Knapsack_sprayer.jpg',
    'Water Pump':
        'https://upload.wikimedia.org/wikipedia/commons/6/61/Irrigation_pump.jpg',
    'Thresher':
        'https://upload.wikimedia.org/wikipedia/commons/a/ae/Threshing_machine.jpg',
  };

  static String getDefaultImage(String equipmentType) {
    return defaultImages[equipmentType] ?? defaultImages['Tractor']!;
  }

  static const List<String> categories = [
    'All',
    'Tractor',
    'Harvester',
    'Rotavator',
    'Cultivator',
    'Seed Drill',
    'Pesticide Sprayer',
    'Water Pump',
    'Thresher',
  ];

  /// Returns empty list — only real machinery added by owners in Firestore is displayed.
  static List<EquipmentModel> getDemoCatalogueNear(double? userLat, double? userLon) => const [];

  static List<EquipmentModel> get demoCatalogue => const [];

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'type': type,
      'pricePerDay': pricePerDay,
      'description': description,
      'imageUrl': imageUrl,
      'ownerPhone': ownerPhone,
      'ownerName': ownerName,
      'isAvailable': isAvailable,
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
      'createdAt': Timestamp.fromDate(createdAt),
      'rating': rating,
      'totalBookings': totalBookings,
      'fuelType': fuelType,
      'powerHp': powerHp,
    };
  }

  factory EquipmentModel.fromMap(Map<String, dynamic> map, {required String docId}) {
    DateTime parsedDate = DateTime.now();
    if (map['createdAt'] != null) {
      if (map['createdAt'] is Timestamp) {
        parsedDate = (map['createdAt'] as Timestamp).toDate();
      } else if (map['createdAt'] is String) {
        parsedDate = DateTime.tryParse(map['createdAt']) ?? DateTime.now();
      }
    }

    final String equipmentType = map['type'] ?? 'Tractor';
    String image = map['imageUrl'] ?? '';
    if (image.isEmpty) {
      image = getDefaultImage(equipmentType);
    }

    return EquipmentModel(
      id: docId,
      name: map['name'] ?? '',
      type: equipmentType,
      pricePerDay: (map['pricePerDay'] is num)
          ? (map['pricePerDay'] as num).toDouble()
          : double.tryParse(map['pricePerDay']?.toString() ?? '0') ?? 0.0,
      description: map['description'] ?? '',
      imageUrl: image,
      ownerPhone: map['ownerPhone'] ?? '',
      ownerName: map['ownerName'] ?? 'Equipment Owner',
      isAvailable: map['isAvailable'] ?? false,
      location: map['location'] ?? 'Village Area',
      latitude: (map['latitude'] is num) ? (map['latitude'] as num).toDouble() : null,
      longitude: (map['longitude'] is num) ? (map['longitude'] as num).toDouble() : null,
      createdAt: parsedDate,
      rating: (map['rating'] is num) ? (map['rating'] as num).toDouble() : 4.8,
      totalBookings: (map['totalBookings'] is int) ? map['totalBookings'] : 24,
      fuelType: map['fuelType'] ?? 'Diesel',
      powerHp: map['powerHp'] ?? '45 HP',
    );
  }

  factory EquipmentModel.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return EquipmentModel.fromMap(data, docId: doc.id);
  }

  EquipmentModel copyWith({
    String? id,
    String? name,
    String? type,
    double? pricePerDay,
    String? description,
    String? imageUrl,
    String? ownerPhone,
    String? ownerName,
    bool? isAvailable,
    String? location,
    double? latitude,
    double? longitude,
    DateTime? createdAt,
    double? rating,
    int? totalBookings,
    String? fuelType,
    String? powerHp,
  }) {
    return EquipmentModel(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      pricePerDay: pricePerDay ?? this.pricePerDay,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      ownerPhone: ownerPhone ?? this.ownerPhone,
      ownerName: ownerName ?? this.ownerName,
      isAvailable: isAvailable ?? this.isAvailable,
      location: location ?? this.location,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      createdAt: createdAt ?? this.createdAt,
      rating: rating ?? this.rating,
      totalBookings: totalBookings ?? this.totalBookings,
      fuelType: fuelType ?? this.fuelType,
      powerHp: powerHp ?? this.powerHp,
    );
  }
}
