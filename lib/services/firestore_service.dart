import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import '../models/equipment_model.dart';
import '../models/booking_model.dart';

class FirestoreService {
  static final FirestoreService _instance = FirestoreService._internal();
  factory FirestoreService() => _instance;
  FirestoreService._internal();

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  CollectionReference get _usersCol => _firestore.collection('Users');
  CollectionReference get _equipmentCol => _firestore.collection('Equipment');
  CollectionReference get _bookingsCol => _firestore.collection('Bookings');

  // ================= USERS ================= //

  Future<UserModel?> getUser(String phone) async {
    try {
      final doc = await _usersCol.doc(phone).get();
      if (doc.exists && doc.data() != null) {
        return UserModel.fromDocument(doc);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // ================= EQUIPMENT ================= //

  static const Set<String> _fakeDemoOwnerPhones = {
    '9876543210',
    '9840123456',
    '9443012345',
  };

  bool _isRealOwnerEquipment(EquipmentModel item) {
    if (item.id.startsWith('catalog-')) return false;
    if (item.name.trim().isEmpty) return false;
    if (_fakeDemoOwnerPhones.contains(item.ownerPhone.trim())) return false;
    return true;
  }

  /// Stream of ONLY real owner-added equipment for the Farmer marketplace (homepage & rentals)
  Stream<List<EquipmentModel>> getAvailableEquipmentStream({
    String? category,
    String? searchQuery,
  }) {
    return _equipmentCol.snapshots().map((snapshot) {
      var list = snapshot.docs
          .map((doc) => EquipmentModel.fromDocument(doc))
          .where(_isRealOwnerEquipment)
          .toList();

      // Filter by category if selected
      if (category != null && category.isNotEmpty && category != 'All') {
        list = list.where((item) => item.type.toLowerCase() == category.toLowerCase()).toList();
      }

      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        final queryLower = searchQuery.toLowerCase().trim();
        list = list.where((item) {
          final nameMatch = item.name.toLowerCase().contains(queryLower);
          final typeMatch = item.type.toLowerCase().contains(queryLower);
          final locMatch = item.location.toLowerCase().contains(queryLower);
          return nameMatch || typeMatch || locMatch;
        }).toList();
      }

      // Sort: Available equipment first, then newest first
      list.sort((a, b) {
        if (a.isAvailable && !b.isAvailable) return -1;
        if (!a.isAvailable && b.isAvailable) return 1;
        return b.createdAt.compareTo(a.createdAt);
      });

      return list;
    });
  }

  /// Stream of equipment belonging strictly to the logged-in owner
  Stream<List<EquipmentModel>> getOwnerEquipmentStream(String ownerPhone) {
    final cleanedOwnerPhone = ownerPhone.trim();
    if (cleanedOwnerPhone.isEmpty) {
      return Stream.value([]);
    }

    return _equipmentCol
        .where('ownerPhone', isEqualTo: cleanedOwnerPhone)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => EquipmentModel.fromDocument(doc))
          .where((item) => _isRealOwnerEquipment(item) && item.ownerPhone.trim() == cleanedOwnerPhone)
          .toList();

      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Add new equipment to Firestore
  Future<String> addEquipment(EquipmentModel equipment) async {
    try {
      final docRef = _equipmentCol.doc();
      final newEquipment = equipment.copyWith(id: docRef.id);
      await docRef.set(newEquipment.toMap()).timeout(const Duration(seconds: 12));
      return docRef.id;
    } catch (e) {
      throw 'Failed to add equipment: $e';
    }
  }

  /// Update an existing equipment listing (price, photo, specs, location, etc.)
  Future<void> updateEquipment(
    EquipmentModel equipment, {
    required String ownerPhone,
  }) async {
    try {
      final cleanedOwnerPhone = ownerPhone.trim();
      final docRef = _equipmentCol.doc(equipment.id);
      final docSnap = await docRef.get().timeout(const Duration(seconds: 10));
      if (!docSnap.exists) {
        throw 'Equipment record not found.';
      }
      final data = docSnap.data() as Map<String, dynamic>? ?? {};
      final docOwnerPhone = (data['ownerPhone'] ?? '').toString().trim();
      if (docOwnerPhone != cleanedOwnerPhone) {
        throw 'Unauthorized: Only the owner who added this equipment can edit it.';
      }
      await docRef.update({
        'name': equipment.name,
        'type': equipment.type,
        'pricePerDay': equipment.pricePerDay,
        'description': equipment.description,
        'imageUrl': equipment.imageUrl,
        'location': equipment.location,
        'latitude': equipment.latitude,
        'longitude': equipment.longitude,
        'powerHp': equipment.powerHp,
        'fuelType': equipment.fuelType,
      }).timeout(const Duration(seconds: 12));
    } catch (e) {
      if (e is String) rethrow;
      throw 'Failed to update equipment: $e';
    }
  }

  /// Update equipment availability toggle (only allowed for the real owner)
  Future<void> updateEquipmentAvailability(
    String equipmentId,
    bool isAvailable, {
    required String ownerPhone,
  }) async {
    try {
      final cleanedOwnerPhone = ownerPhone.trim();
      final docRef = _equipmentCol.doc(equipmentId);
      final docSnap = await docRef.get();
      if (!docSnap.exists) {
        throw 'Equipment record not found.';
      }
      final data = docSnap.data() as Map<String, dynamic>? ?? {};
      final docOwnerPhone = (data['ownerPhone'] ?? '').toString().trim();
      if (docOwnerPhone != cleanedOwnerPhone) {
        throw 'Unauthorized: Only the owner who added this equipment can change its availability.';
      }
      await docRef.update({
        'isAvailable': isAvailable,
      });
    } catch (e) {
      if (e is String) rethrow;
      throw 'Failed to update availability: $e';
    }
  }

  /// Delete equipment (only allowed for the real owner)
  Future<void> deleteEquipment(
    String equipmentId, {
    required String ownerPhone,
  }) async {
    try {
      final cleanedOwnerPhone = ownerPhone.trim();
      final docRef = _equipmentCol.doc(equipmentId);
      final docSnap = await docRef.get();
      if (docSnap.exists) {
        final data = docSnap.data() as Map<String, dynamic>? ?? {};
        final docOwnerPhone = (data['ownerPhone'] ?? '').toString().trim();
        if (docOwnerPhone != cleanedOwnerPhone) {
          throw 'Unauthorized: Only the owner who added this equipment can delete it.';
        }
        await docRef.delete();
      }
    } catch (e) {
      if (e is String) rethrow;
      throw 'Failed to delete equipment: $e';
    }
  }

  /// Fetch single equipment details
  Future<EquipmentModel?> getEquipmentById(String equipmentId) async {
    try {
      final doc = await _equipmentCol.doc(equipmentId).get();
      if (doc.exists && doc.data() != null) {
        return EquipmentModel.fromDocument(doc);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // ================= BOOKINGS ================= //

  /// Confirm a new booking and mark equipment as rented
  Future<String> createBooking(BookingModel booking) async {
    try {
      final batch = _firestore.batch();
      final bookingDocRef = _bookingsCol.doc();

      final newBooking = booking.copyWith(id: bookingDocRef.id);
      batch.set(bookingDocRef, newBooking.toMap());

      // Mark equipment as unavailable/rented
      final equipmentDocRef = _equipmentCol.doc(booking.equipmentId);
      batch.set(equipmentDocRef, {'isAvailable': false}, SetOptions(merge: true));

      await batch.commit();
      return bookingDocRef.id;
    } catch (e) {
      throw 'Failed to create booking: $e';
    }
  }

  /// Stream of bookings made by a Farmer
  Stream<List<BookingModel>> getFarmerBookingsStream(String farmerPhone) {
    return _bookingsCol
        .where('farmerPhone', isEqualTo: farmerPhone)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) => BookingModel.fromDocument(doc)).toList();
      list.sort((a, b) => b.bookingDate.compareTo(a.bookingDate));
      return list;
    });
  }

  /// Stream of incoming rental bookings for an Equipment Owner
  Stream<List<BookingModel>> getOwnerBookingsStream(String ownerPhone) {
    return _bookingsCol
        .where('ownerPhone', isEqualTo: ownerPhone)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) => BookingModel.fromDocument(doc)).toList();
      list.sort((a, b) => b.bookingDate.compareTo(a.bookingDate));
      return list;
    });
  }

  /// Mark booking completed and set equipment back to available
  Future<void> completeBooking(String bookingId, String equipmentId) async {
    try {
      final batch = _firestore.batch();

      final bookingDocRef = _bookingsCol.doc(bookingId);
      batch.set(bookingDocRef, {'status': 'Completed'}, SetOptions(merge: true));

      if (equipmentId.isNotEmpty) {
        final equipmentDocRef = _equipmentCol.doc(equipmentId);
        batch.set(equipmentDocRef, {'isAvailable': true}, SetOptions(merge: true));
      }

      await batch.commit();
    } catch (e) {
      throw 'Failed to complete booking: $e';
    }
  }

  /// Cancel an active booking and release machinery back to Available state
  Future<void> cancelBooking(String bookingId, String equipmentId) async {
    try {
      final batch = _firestore.batch();

      if (bookingId.isNotEmpty) {
        final bookingDocRef = _bookingsCol.doc(bookingId);
        batch.set(bookingDocRef, {'status': 'Cancelled'}, SetOptions(merge: true));
      }

      if (equipmentId.isNotEmpty) {
        final equipmentDocRef = _equipmentCol.doc(equipmentId);
        batch.set(equipmentDocRef, {'isAvailable': true}, SetOptions(merge: true));
      }

      await batch.commit();
    } catch (e) {
      throw 'Failed to cancel booking: $e';
    }
  }
}
