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

  /// Stream of all equipment for the Farmer marketplace
  Stream<List<EquipmentModel>> getAvailableEquipmentStream({
    String? category,
    String? searchQuery,
  }) {
    return _equipmentCol.snapshots().map((snapshot) {
      final firestoreList = snapshot.docs.map((doc) => EquipmentModel.fromDocument(doc)).toList();

      // Combine with default catalog (so all machinery types are always visible)
      final Map<String, EquipmentModel> combinedMap = {};

      for (final demo in EquipmentModel.demoCatalogue) {
        combinedMap[demo.id] = demo;
      }

      for (final item in firestoreList) {
        combinedMap[item.id] = item;
      }

      var list = combinedMap.values.toList();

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

      // Sort: Available equipment first, then by date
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
      final firestoreList =
          snapshot.docs.map((doc) => EquipmentModel.fromDocument(doc)).toList();

      final Map<String, EquipmentModel> ownedMap = {};
      for (final demo in EquipmentModel.demoCatalogue) {
        if (demo.ownerPhone.trim() == cleanedOwnerPhone) {
          ownedMap[demo.id] = demo;
        }
      }
      for (final item in firestoreList) {
        if (item.ownerPhone.trim() == cleanedOwnerPhone) {
          ownedMap[item.id] = item;
        }
      }

      final list = ownedMap.values.toList();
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
        final matchingDemo = EquipmentModel.demoCatalogue.where(
          (e) => e.id == equipmentId && e.ownerPhone.trim() == cleanedOwnerPhone,
        );
        if (matchingDemo.isEmpty) {
          throw 'Unauthorized: Only the owner who added this equipment can change its availability.';
        }
        final toSave = matchingDemo.first.copyWith(id: equipmentId, isAvailable: isAvailable);
        await docRef.set(toSave.toMap(), SetOptions(merge: true));
      } else {
        final data = docSnap.data() as Map<String, dynamic>? ?? {};
        final docOwnerPhone = (data['ownerPhone'] ?? '').toString().trim();
        if (docOwnerPhone != cleanedOwnerPhone) {
          throw 'Unauthorized: Only the owner who added this equipment can change its availability.';
        }
        await docRef.update({
          'isAvailable': isAvailable,
        });
      }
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
