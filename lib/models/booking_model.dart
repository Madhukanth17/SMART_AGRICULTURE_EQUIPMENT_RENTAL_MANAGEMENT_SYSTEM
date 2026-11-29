import 'package:cloud_firestore/cloud_firestore.dart';

class BookingModel {
  final String id;
  final String equipmentId;
  final String equipmentName;
  final String equipmentImage;
  final String farmerPhone;
  final String farmerName;
  final String ownerPhone;
  final int days;
  final double pricePerDay;
  final double totalAmount;
  final String smsAlertPhone;
  final DateTime bookingDate;
  final String status; // 'Confirmed', 'Completed'
  final bool needDriver;
  final double driverCharge;

  BookingModel({
    required this.id,
    required this.equipmentId,
    required this.equipmentName,
    required this.equipmentImage,
    required this.farmerPhone,
    required this.farmerName,
    required this.ownerPhone,
    required this.days,
    required this.pricePerDay,
    required this.totalAmount,
    required this.smsAlertPhone,
    required this.bookingDate,
    this.status = 'Confirmed',
    this.needDriver = false,
    this.driverCharge = 0.0,
  });

  bool get isConfirmed => status == 'Confirmed';
  bool get isCompleted => status == 'Completed';
  bool get isCancelled => status == 'Cancelled';

  Map<String, dynamic> toMap() {
    return {
      'equipmentId': equipmentId,
      'equipmentName': equipmentName,
      'equipmentImage': equipmentImage,
      'farmerPhone': farmerPhone,
      'farmerName': farmerName,
      'ownerPhone': ownerPhone,
      'days': days,
      'pricePerDay': pricePerDay,
      'totalAmount': totalAmount,
      'smsAlertPhone': smsAlertPhone,
      'bookingDate': Timestamp.fromDate(bookingDate),
      'status': status,
      'needDriver': needDriver,
      'driverCharge': driverCharge,
    };
  }

  factory BookingModel.fromMap(Map<String, dynamic> map, {required String docId}) {
    DateTime parsedDate = DateTime.now();
    if (map['bookingDate'] != null) {
      if (map['bookingDate'] is Timestamp) {
        parsedDate = (map['bookingDate'] as Timestamp).toDate();
      } else if (map['bookingDate'] is String) {
        parsedDate = DateTime.tryParse(map['bookingDate']) ?? DateTime.now();
      }
    }

    return BookingModel(
      id: docId,
      equipmentId: map['equipmentId'] ?? '',
      equipmentName: map['equipmentName'] ?? '',
      equipmentImage: map['equipmentImage'] ?? '',
      farmerPhone: map['farmerPhone'] ?? '',
      farmerName: map['farmerName'] ?? '',
      ownerPhone: map['ownerPhone'] ?? '',
      days: (map['days'] is int)
          ? map['days']
          : int.tryParse(map['days']?.toString() ?? '1') ?? 1,
      pricePerDay: (map['pricePerDay'] is num)
          ? (map['pricePerDay'] as num).toDouble()
          : double.tryParse(map['pricePerDay']?.toString() ?? '0') ?? 0.0,
      totalAmount: (map['totalAmount'] is num)
          ? (map['totalAmount'] as num).toDouble()
          : double.tryParse(map['totalAmount']?.toString() ?? '0') ?? 0.0,
      smsAlertPhone: map['smsAlertPhone'] ?? '',
      bookingDate: parsedDate,
      status: map['status'] ?? 'Confirmed',
      needDriver: map['needDriver'] ?? false,
      driverCharge: (map['driverCharge'] is num)
          ? (map['driverCharge'] as num).toDouble()
          : double.tryParse(map['driverCharge']?.toString() ?? '0') ?? 0.0,
    );
  }

  factory BookingModel.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return BookingModel.fromMap(data, docId: doc.id);
  }

  BookingModel copyWith({
    String? id,
    String? equipmentId,
    String? equipmentName,
    String? equipmentImage,
    String? farmerPhone,
    String? farmerName,
    String? ownerPhone,
    int? days,
    double? pricePerDay,
    double? totalAmount,
    String? smsAlertPhone,
    DateTime? bookingDate,
    String? status,
    bool? needDriver,
    double? driverCharge,
  }) {
    return BookingModel(
      id: id ?? this.id,
      equipmentId: equipmentId ?? this.equipmentId,
      equipmentName: equipmentName ?? this.equipmentName,
      equipmentImage: equipmentImage ?? this.equipmentImage,
      farmerPhone: farmerPhone ?? this.farmerPhone,
      farmerName: farmerName ?? this.farmerName,
      ownerPhone: ownerPhone ?? this.ownerPhone,
      days: days ?? this.days,
      pricePerDay: pricePerDay ?? this.pricePerDay,
      totalAmount: totalAmount ?? this.totalAmount,
      smsAlertPhone: smsAlertPhone ?? this.smsAlertPhone,
      bookingDate: bookingDate ?? this.bookingDate,
      status: status ?? this.status,
      needDriver: needDriver ?? this.needDriver,
      driverCharge: driverCharge ?? this.driverCharge,
    );
  }
}
