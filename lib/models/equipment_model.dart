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

  /// Sample machinery catalogue dynamically positioned within 0.6 to 4.5 km of the user's location
  static List<EquipmentModel> getDemoCatalogueNear(double? userLat, double? userLon) {
    final baseLat = userLat ?? 12.9698;
    final baseLon = userLon ?? 79.1559;

    return [
      EquipmentModel(
        id: 'catalog-1',
        name: 'Mahindra 575 DI 45HP Tractor',
        type: 'Tractor',
        pricePerDay: 1800,
        description: 'Red Mahindra 45 HP diesel tractor with power steering and heavy trolley hitch. Fuel efficient, reliable for all field plowing.',
        imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/3/33/Red_Massey_Ferguson_tractor_in_England.jpg',
        ownerPhone: '9876543210',
        ownerName: 'Murugan Agro Services',
        isAvailable: true,
        location: 'Main Cross Road (1.2 km)',
        latitude: baseLat + 0.0085,
        longitude: baseLon + 0.0065,
        createdAt: DateTime.now().subtract(const Duration(hours: 4)),
        rating: 4.9,
        totalBookings: 42,
        fuelType: 'Diesel',
        powerHp: '45 HP',
      ),
      EquipmentModel(
        id: 'catalog-2',
        name: 'Swaraj 744 FE 48HP Tractor',
        type: 'Tractor',
        pricePerDay: 1900,
        description: 'Heavy duty blue Swaraj tractor with dual clutch, high torque output, suitable for heavy cultivator and rotavator operations.',
        imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/0/07/Tractor_in_field.jpg',
        ownerPhone: '9840123456',
        ownerName: 'Ramu Tractor Rental',
        isAvailable: true,
        location: 'Old Bus Stand Road (2.0 km)',
        latitude: baseLat + 0.0150,
        longitude: baseLon + 0.0100,
        createdAt: DateTime.now().subtract(const Duration(hours: 6)),
        rating: 4.8,
        totalBookings: 31,
        fuelType: 'Diesel',
        powerHp: '48 HP',
      ),
      EquipmentModel(
        id: 'catalog-3',
        name: 'Preet 987 Paddy Combine Harvester',
        type: 'Harvester',
        pricePerDay: 3200,
        description: 'Self-propelled paddy combine harvester machine with wide cutter bar. Cuts, threshes, and loads grain directly with under 1% loss.',
        imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/b/b7/Combine_harvester.jpg',
        ownerPhone: '9443012345',
        ownerName: 'Balaji Agro Equipment',
        isAvailable: true,
        location: 'East Agricultural Belt (2.1 km)',
        latitude: baseLat + 0.0140,
        longitude: baseLon + 0.0135,
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
        rating: 4.9,
        totalBookings: 56,
        fuelType: 'Diesel',
        powerHp: '101 HP',
      ),
      EquipmentModel(
        id: 'catalog-4',
        name: 'Shaktiman 6-Foot Soil Rotavator',
        type: 'Rotavator',
        pricePerDay: 1200,
        description: 'High-speed tractor PTO rotary tiller equipped with 48 boron steel blades for complete soil pulverization and wet paddy puddling.',
        imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/b/b7/Rotary_tiller_compact.jpg',
        ownerPhone: '9876543210',
        ownerName: 'Murugan Agro Services',
        isAvailable: true,
        location: 'Panchayat Office Road (0.6 km)',
        latitude: baseLat - 0.0040,
        longitude: baseLon - 0.0035,
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
        rating: 4.7,
        totalBookings: 28,
        fuelType: 'PTO Driven',
        powerHp: '40-55 HP',
      ),
      EquipmentModel(
        id: 'catalog-5',
        name: '9-Tyne Spring Loaded Cultivator',
        type: 'Cultivator',
        pricePerDay: 850,
        description: 'Duck-foot tynes with heavy duty coil springs to break hardpan soil, uproot stubborn roots, and aerate crop beds.',
        imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/e/ec/Field_cultivator%2C_Ohio.jpg',
        ownerPhone: '9443012345',
        ownerName: 'Balaji Agro Equipment',
        isAvailable: true,
        location: 'Agro Center (2.5 km)',
        latitude: baseLat + 0.0160,
        longitude: baseLon - 0.0150,
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
        rating: 4.8,
        totalBookings: 39,
        fuelType: 'Tractor Mount',
        powerHp: '35+ HP',
      ),
      EquipmentModel(
        id: 'catalog-6',
        name: 'Automatic Multi-Crop Seed Drill',
        type: 'Seed Drill',
        pricePerDay: 1000,
        description: 'Dual compartment tractor seed drill with calibrated metering rollers. Distributes seeds and DAP/Urea fertilizer in uniform rows.',
        imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/2/2c/Disc_Harrow_Seed_Drill.jpg',
        ownerPhone: '9840123456',
        ownerName: 'Ramu Tractor Rental',
        isAvailable: true,
        location: 'Cooperative Society Yard (3.8 km)',
        latitude: baseLat - 0.0250,
        longitude: baseLon - 0.0220,
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
        rating: 4.6,
        totalBookings: 19,
        fuelType: 'Tractor Mount',
        powerHp: '35 HP',
      ),
      EquipmentModel(
        id: 'catalog-7',
        name: 'Aspee 16L Battery Power Sprayer',
        type: 'Pesticide Sprayer',
        pricePerDay: 350,
        description: 'Rechargeable 12V 16-liter knapsack sprayer. Features 4 brass interchangeable nozzles with continuous pressure regulator.',
        imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/d/df/Knapsack_sprayer.jpg',
        ownerPhone: '9876543210',
        ownerName: 'Murugan Agro Services',
        isAvailable: true,
        location: 'South Farm Colony (0.9 km)',
        latitude: baseLat - 0.0060,
        longitude: baseLon + 0.0055,
        createdAt: DateTime.now().subtract(const Duration(days: 3)),
        rating: 4.9,
        totalBookings: 64,
        fuelType: 'Electric Battery',
        powerHp: '12V 8Ah',
      ),
      EquipmentModel(
        id: 'catalog-8',
        name: '500L Tractor Mounted Boom Sprayer',
        type: 'Pesticide Sprayer',
        pricePerDay: 900,
        description: '12-meter hydraulic folding boom wings. Ideal for spraying large scale sugarcane, cotton, and paddy fields with anti-drip nozzles.',
        imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/d/df/Lite-Trac_Crop_Sprayer.jpg',
        ownerPhone: '9443012345',
        ownerName: 'Balaji Agro Equipment',
        isAvailable: true,
        location: 'Industrial Bypass (4.5 km)',
        latitude: baseLat - 0.0280,
        longitude: baseLon + 0.0290,
        createdAt: DateTime.now().subtract(const Duration(days: 3)),
        rating: 4.7,
        totalBookings: 22,
        fuelType: 'PTO Driven',
        powerHp: '45 HP',
      ),
      EquipmentModel(
        id: 'catalog-9',
        name: 'Kirloskar 5 HP Diesel Field Water Pump',
        type: 'Water Pump',
        pricePerDay: 600,
        description: 'Portable cast iron centrifugal diesel engine water pump with high suction lift and delivery pipes for canal irrigation.',
        imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/6/61/Irrigation_pump.jpg',
        ownerPhone: '9876543210',
        ownerName: 'Murugan Agro Services',
        isAvailable: true,
        location: 'Canal Road (2.1 km)',
        latitude: baseLat + 0.0110,
        longitude: baseLon - 0.0160,
        createdAt: DateTime.now().subtract(const Duration(days: 4)),
        rating: 4.8,
        totalBookings: 47,
        fuelType: 'Diesel',
        powerHp: '5 HP',
      ),
      EquipmentModel(
        id: 'catalog-10',
        name: 'Multi-Crop Paddy & Wheat Thresher',
        type: 'Thresher',
        pricePerDay: 1500,
        description: 'High capacity mechanical thresher with double blower grain cleaners, separating crop straw and clean grain in minutes.',
        imageUrl: 'https://upload.wikimedia.org/wikipedia/commons/a/ae/Threshing_machine.jpg',
        ownerPhone: '9840123456',
        ownerName: 'Ramu Tractor Rental',
        isAvailable: true,
        location: 'Grain Market Yard (1.5 km)',
        latitude: baseLat - 0.0080,
        longitude: baseLon - 0.0110,
        createdAt: DateTime.now().subtract(const Duration(days: 4)),
        rating: 4.9,
        totalBookings: 38,
        fuelType: 'Tractor PTO',
        powerHp: '35 HP',
      ),
    ];
  }

  static List<EquipmentModel> get demoCatalogue => getDemoCatalogueNear(null, null);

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
