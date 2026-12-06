import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/booking_model.dart';
import '../../models/equipment_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/sms_service.dart';
import '../../widgets/equipment_card.dart';
import '../../widgets/top_notification_banner.dart';
import '../auth/login_screen.dart';
import '../farmer/farmer_dashboard.dart';
import 'add_equipment_screen.dart';
import 'owner_bookings_screen.dart';
import 'owner_profile_screen.dart';

class OwnerDashboard extends StatefulWidget {
  const OwnerDashboard({Key? key}) : super(key: key);

  @override
  State<OwnerDashboard> createState() => _OwnerDashboardState();
}

class _OwnerDashboardState extends State<OwnerDashboard> {
  final _authService = AuthService();
  final _firestoreService = FirestoreService();

  static final Map<String, DateTime> _sessionLastNotifSeen = {};

  int _currentIndex = 0;
  String _selectedCategoryFilter = 'All';
  StreamSubscription<List<BookingModel>>? _bookingAlertSub;
  final Set<String> _knownBookingIds = {};
  bool _initialBookingsLoaded = false;
  bool _smsRelayEnabled = SmsService.isRelayActive;
  DateTime? _lastNotifSeenAt;

  @override
  void initState() {
    super.initState();
    _loadLastNotifSeen();
    _startIncomingBookingListener();
    _autoStartRelayIfPermitted();
  }

  Future<void> _loadLastNotifSeen() async {
    final phone = AuthService.currentUser?.phone.trim() ?? '';
    if (phone.isEmpty) return;

    if (_sessionLastNotifSeen.containsKey(phone)) {
      if (mounted) {
        setState(() => _lastNotifSeenAt = _sessionLastNotifSeen[phone]);
      }
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('Users')
          .doc(phone)
          .get()
          .timeout(const Duration(seconds: 5));
      if (doc.exists && doc.data() != null) {
        final raw = doc.data()!['lastNotifSeenAt'];
        DateTime? parsed;
        if (raw is Timestamp) {
          parsed = raw.toDate();
        } else if (raw is String && raw.isNotEmpty) {
          parsed = DateTime.tryParse(raw);
        }
        if (parsed != null) {
          _sessionLastNotifSeen[phone] = parsed;
          if (mounted) {
            setState(() => _lastNotifSeenAt = parsed);
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _markNotificationsRead() async {
    final phone = AuthService.currentUser?.phone.trim() ?? '';
    final now = DateTime.now();
    if (phone.isNotEmpty) {
      _sessionLastNotifSeen[phone] = now;
    }
    if (mounted) {
      setState(() => _lastNotifSeenAt = now);
    }
    if (phone.isNotEmpty) {
      try {
        await FirebaseFirestore.instance.collection('Users').doc(phone).set(
          {'lastNotifSeenAt': now.toIso8601String()},
          SetOptions(merge: true),
        );
      } catch (_) {}
    }
  }

  bool _isBookingUnread(BookingModel b) {
    if (_lastNotifSeenAt == null) {
      return b.isConfirmed;
    }
    return b.bookingDate.isAfter(_lastNotifSeenAt!);
  }

  void _showNotificationsPanel(List<BookingModel> bookings) {
    final unreadSnapshot = bookings.where(_isBookingUnread).map((b) => b.id).toSet();

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: const EdgeInsets.only(top: 64, right: 14, left: 14),
            child: Material(
              color: Colors.white,
              elevation: 12,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420, maxHeight: 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF1B5E20), Color(0xFF2E7D32)],
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.notifications_active_rounded, color: Color(0xFFF9A825), size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Booking Notifications',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  unreadSnapshot.isEmpty
                                      ? '${bookings.length} total booking(s)'
                                      : '${unreadSnapshot.length} new farmer booking(s)',
                                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          if (unreadSnapshot.isNotEmpty)
                            TextButton(
                              onPressed: () {
                                _markNotificationsRead();
                                Navigator.pop(dialogCtx);
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: const Color(0xFFF9A825),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                minimumSize: Size.zero,
                              ),
                              child: const Text(
                                'Mark read',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.white, size: 20),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () => Navigator.pop(dialogCtx),
                          ),
                        ],
                      ),
                    ),

                    // Body
                    if (bookings.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: const BoxDecoration(
                                color: Color(0xFFE8F5E9),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.notifications_none_rounded, size: 34, color: Color(0xFF1B5E20)),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'No Farmer Bookings Yet',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.black87),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Whenever a farmer books your machinery, the alert will appear right here.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                            ),
                          ],
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.all(12),
                          itemCount: bookings.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, index) {
                            final b = bookings[index];
                            final isUnread = unreadSnapshot.contains(b.id);
                            final dateStr = DateFormat('dd MMM, hh:mm a').format(b.bookingDate);
                            final statusColor = b.isConfirmed
                                ? const Color(0xFF2E7D32)
                                : (b.isCompleted ? Colors.blueGrey : Colors.red[700]!);

                            return InkWell(
                              onTap: () {
                                Navigator.pop(dialogCtx);
                                _markNotificationsRead();
                                setState(() => _currentIndex = 2);
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isUnread ? const Color(0xFFF1F8E9) : const Color(0xFFFAFAFA),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isUnread ? const Color(0xFF66BB6A) : Colors.grey[200]!,
                                    width: isUnread ? 1.4 : 1,
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: SizedBox(
                                        width: 52,
                                        height: 52,
                                        child: Image.network(
                                          b.equipmentImage,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Container(
                                            color: const Color(0xFFE8F5E9),
                                            child: const Icon(Icons.agriculture, color: Color(0xFF1B5E20), size: 24),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  b.equipmentName,
                                                  style: const TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: Color(0xFF1B5E20),
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (isUnread)
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: Colors.red[600],
                                                    borderRadius: BorderRadius.circular(8),
                                                  ),
                                                  child: const Text(
                                                    'NEW',
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 9,
                                                      fontWeight: FontWeight.w900,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            'Booked by ${b.farmerName} (+91 ${SmsService.cleanPhone(b.smsAlertPhone.isNotEmpty ? b.smsAlertPhone : b.farmerPhone)})',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.black87,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${b.days} ${b.days == 1 ? "Day" : "Days"} • Cash ₹${b.totalAmount.toStringAsFixed(0)} • ${b.needDriver ? "Driver" : "Self"}',
                                            style: TextStyle(fontSize: 11, color: Colors.grey[700]),
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                b.status,
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: statusColor,
                                                ),
                                              ),
                                              Text(
                                                dateStr,
                                                style: TextStyle(fontSize: 10.5, color: Colors.grey[500]),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    if (bookings.isNotEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                        decoration: BoxDecoration(
                          border: Border(top: BorderSide(color: Colors.grey[200]!)),
                        ),
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(dialogCtx);
                            _markNotificationsRead();
                            setState(() => _currentIndex = 2);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1B5E20),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.assignment_outlined, size: 16),
                          label: const Text('Open Rental Requests', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ).then((_) {
      if (unreadSnapshot.isNotEmpty) {
        _markNotificationsRead();
      }
    });
  }

  Future<void> _autoStartRelayIfPermitted() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final hasPerm = await SmsService.hasAndroidSmsPermission();
    if (hasPerm && mounted) {
      await _toggleAndroidSmsRelay(true);
    }
  }

  @override
  void dispose() {
    _bookingAlertSub?.cancel();
    super.dispose();
  }

  void _startIncomingBookingListener() {
    final owner = AuthService.currentUser;
    if (owner == null || owner.phone.trim().isEmpty) return;

    _bookingAlertSub =
        _firestoreService.getOwnerBookingsStream(owner.phone).listen((bookings) {
      if (!_initialBookingsLoaded) {
        for (final b in bookings) {
          _knownBookingIds.add(b.id);
        }
        _initialBookingsLoaded = true;
        return;
      }

      for (final b in bookings) {
        if (!_knownBookingIds.contains(b.id)) {
          _knownBookingIds.add(b.id);
          if (b.isConfirmed && mounted) {
            TopNotificationBanner.show(
              context: context,
              title: 'New Booking: ${b.equipmentName}',
              sender: 'Owner Alert',
              phone: b.farmerPhone,
              message:
                  '${b.farmerName} booked for ${b.days} day(s) • Cash: ₹${b.totalAmount.toStringAsFixed(0)}',
              onTap: () {
                if (mounted) setState(() => _currentIndex = 2);
              },
            );
          }
        }
      }
    });
  }

  Future<void> _toggleAndroidSmsRelay(bool enable) async {
    setState(() => _smsRelayEnabled = enable);
    if (enable) {
      await SmsService.startAndroidSmsRelay(
        onDispatched: (ownerPhone, equipmentName, success) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                success
                    ? 'Free SIM SMS dispatched to +91 $ownerPhone ($equipmentName)'
                    : 'Failed to send SIM SMS to +91 $ownerPhone (grant SMS permission)',
              ),
              backgroundColor: success ? const Color(0xFF2E7D32) : Colors.orange[800],
            ),
          );
        },
      );
    } else {
      await SmsService.stopAndroidSmsRelay();
    }
  }

  final List<String> _categories = [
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

  Color _getCategoryColor(String cat) {
    switch (cat) {
      case 'Tractor':
        return const Color(0xFFE65100);
      case 'Harvester':
        return const Color(0xFFF57F17);
      case 'Rotavator':
        return const Color(0xFF00796B);
      case 'Cultivator':
        return const Color(0xFFC2185B);
      case 'Seed Drill':
        return const Color(0xFF2E7D32);
      case 'Pesticide Sprayer':
        return const Color(0xFF7B1FA2);
      case 'Water Pump':
        return const Color(0xFF0288D1);
      case 'Thresher':
        return const Color(0xFF6D4C41);
      default:
        return const Color(0xFF1B5E20);
    }
  }

  void _handleLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Logout', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Are you sure you want to log out of AgriRental?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1B5E20),
              foregroundColor: Colors.white,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (shouldLogout == true) {
      await _authService.logout();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  void _switchToFarmerPortal() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const FarmerDashboard()),
    );
  }

  Future<void> _handleToggleAvailability(EquipmentModel eq, bool newValue) async {
    final ownerPhone = AuthService.currentUser?.phone ?? '';
    try {
      await _firestoreService.updateEquipmentAvailability(
        eq.id,
        newValue,
        ownerPhone: ownerPhone,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${eq.name} is now ${newValue ? "Available for Rent (in Color)" : "Offline (Black & White)"}.',
          ),
          backgroundColor: newValue ? const Color(0xFF2E7D32) : Colors.grey[800],
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _handleSetAllAvailability(List<EquipmentModel> list, bool status) async {
    if (list.isEmpty) return;
    final ownerPhone = AuthService.currentUser?.phone ?? '';
    try {
      for (final eq in list) {
        await _firestoreService.updateEquipmentAvailability(
          eq.id,
          status,
          ownerPhone: ownerPhone,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(status
              ? 'All ${list.length} equipments are now Available (Visible in Color).'
              : 'All ${list.length} equipments are now Offline (Black & White).'),
          backgroundColor: status ? const Color(0xFF2E7D32) : Colors.black87,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
      );
    }
  }

  void _openEditEquipment(EquipmentModel eq) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddEquipmentScreen(equipmentToEdit: eq),
      ),
    );
  }

  Future<void> _handleDeleteEquipment(EquipmentModel eq) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Equipment', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to remove "${eq.name}" from your rental listings?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red[700],
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final ownerPhone = AuthService.currentUser?.phone ?? '';
    try {
      await _firestoreService.deleteEquipment(eq.id, ownerPhone: ownerPhone);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Equipment removed from listings.'),
          backgroundColor: Color(0xFF2E7D32),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ownerName = AuthService.currentUser?.fullName ?? 'Equipment Owner';

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      appBar: AppBar(
        titleSpacing: 16,
        toolbarHeight: 68,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.18),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.agriculture_rounded,
                color: Color(0xFFF9A825),
                size: 26,
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Text(
                      'AgriRental',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                    ),
                    SizedBox(width: 6),
                    Text(
                      'OWNER PORTAL',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFF9A825),
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
                Text(
                  'Owner: $ownerName',
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ],
            ),
          ],
        ),
        backgroundColor: const Color(0xFF1B5E20),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          // Direct Top AppBar Profile Button
          InkWell(
            onTap: () => setState(() => _currentIndex = 3),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _currentIndex == 3
                    ? const Color(0xFFF9A825)
                    : Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.person,
                    size: 16,
                    color: _currentIndex == 3 ? const Color(0xFF1B5E20) : Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Profile',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _currentIndex == 3 ? const Color(0xFF1B5E20) : Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
            child: ElevatedButton.icon(
              onPressed: _switchToFarmerPortal,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF9A825),
                foregroundColor: const Color(0xFF1B5E20),
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              icon: const Icon(Icons.swap_horiz, size: 16, color: Color(0xFF1B5E20)),
              label: const Text(
                'Farmer View',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
              ),
            ),
          ),
          // Top-Right Owner Booking Notification Icon
          StreamBuilder<List<BookingModel>>(
            stream: AuthService.currentUser != null
                ? _firestoreService.getOwnerBookingsStream(AuthService.currentUser!.phone)
                : const Stream.empty(),
            builder: (context, snapshot) {
              final bookings = snapshot.data ?? [];
              final unreadCount = bookings.where(_isBookingUnread).length;

              return IconButton(
                tooltip: 'Booking Notifications',
                onPressed: () => _showNotificationsPanel(bookings),
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      unreadCount > 0
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_outlined,
                      size: 25,
                      color: unreadCount > 0 ? const Color(0xFFF9A825) : Colors.white,
                    ),
                    if (unreadCount > 0)
                      Positioned(
                        right: -5,
                        top: -4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                          decoration: BoxDecoration(
                            color: Colors.red[600],
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF1B5E20), width: 1.5),
                          ),
                          child: Center(
                            child: Text(
                              unreadCount > 9 ? '9+' : '$unreadCount',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout, size: 22),
            tooltip: 'Logout',
            onPressed: _handleLogout,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _buildMyEquipmentTab(),
          AddEquipmentScreen(
            onEquipmentAdded: () {
              setState(() => _currentIndex = 0);
            },
          ),
          const OwnerBookingsScreen(),
          const OwnerProfileScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        indicatorColor: const Color(0xFF1B5E20).withOpacity(0.15),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.agriculture_outlined),
            selectedIcon: Icon(Icons.agriculture, color: Color(0xFF1B5E20)),
            label: 'My Machinery',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle, color: Color(0xFF1B5E20)),
            label: 'Add Equipment',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment, color: Color(0xFF1B5E20)),
            label: 'Rental Requests',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: Color(0xFF1B5E20)),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _buildMyEquipmentTab() {
    final owner = AuthService.currentUser;
    if (owner == null) {
      return const Center(child: Text('Please login to manage your machinery.'));
    }

    return StreamBuilder<List<EquipmentModel>>(
      stream: _firestoreService.getOwnerEquipmentStream(owner.phone),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF1B5E20)),
          );
        }

        final equipmentList = snapshot.data ?? [];

        if (equipmentList.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE8F5E9),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.agriculture_rounded, size: 36, color: Color(0xFF1B5E20)),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'No Machinery Listed Yet',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Only equipment added by you (${owner.fullName}) will appear here so you can manage availability.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => setState(() => _currentIndex = 1),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1B5E20),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add Your First Equipment', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          );
        }

        final activeCount = equipmentList.where((e) => e.isAvailable).length;
        final offlineCount = equipmentList.where((e) => !e.isAvailable).length;

        var filteredList = equipmentList;
        if (_selectedCategoryFilter != 'All') {
          filteredList = equipmentList.where((e) => e.type == _selectedCategoryFilter).toList();
        }

        return CustomScrollView(
          slivers: [
            // Clean Control & Status Bar (NO FAKE METRICS)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Status Strip: Available vs Offline
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey[200]!),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.03),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Color(0xFF2E7D32),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Available: $activeCount',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1B5E20)),
                              ),
                              const SizedBox(width: 14),
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.grey[400],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Offline: $offlineCount',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.grey[700]),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              TextButton(
                                onPressed: () => _handleSetAllAvailability(equipmentList, true),
                                style: TextButton.styleFrom(
                                  backgroundColor: const Color(0xFFE8F5E9),
                                  foregroundColor: const Color(0xFF2E7D32),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: const Text('Set All Live', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              ),
                              const SizedBox(width: 6),
                              TextButton(
                                onPressed: () => _handleSetAllAvailability(equipmentList, false),
                                style: TextButton.styleFrom(
                                  backgroundColor: Colors.grey[100],
                                  foregroundColor: Colors.grey[800],
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: const Text('Set All Offline', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: _smsRelayEnabled ? const Color(0xFFE8F5E9) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _smsRelayEnabled ? const Color(0xFF2E7D32) : Colors.grey[300]!,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.cell_tower_rounded,
                              size: 18,
                              color: _smsRelayEnabled ? const Color(0xFF1B5E20) : Colors.grey[600],
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Free Android SIM SMS Relay (Auto-sends Web bookings via your SIM)',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                              ),
                            ),
                            Switch(
                              value: _smsRelayEnabled,
                              activeThumbColor: const Color(0xFF1B5E20),
                              onChanged: _toggleAndroidSmsRelay,
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),

                    // Category Filter Chips
                    SizedBox(
                      height: 34,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _categories.length,
                        itemBuilder: (context, index) {
                          final cat = _categories[index];
                          final isSelected = _selectedCategoryFilter == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(cat),
                              selected: isSelected,
                              onSelected: (selected) {
                                setState(() => _selectedCategoryFilter = cat);
                              },
                              selectedColor: _getCategoryColor(cat),
                              labelStyle: TextStyle(
                                color: isSelected ? Colors.white : Colors.black87,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                fontSize: 11,
                              ),
                              backgroundColor: Colors.grey[100],
                              side: BorderSide(
                                color: isSelected ? _getCategoryColor(cat) : Colors.grey[300]!,
                              ),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Section Heading
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Your Equipment Fleet (${filteredList.length})',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF1B5E20),
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => setState(() => _currentIndex = 1),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1B5E20),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Add Machinery', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // 4-Column Responsive Grid View
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
              sliver: SliverLayoutBuilder(
                builder: (context, constraints) {
                  int crossAxisCount = 2;
                  if (constraints.crossAxisExtent > 1150) {
                    crossAxisCount = 4;
                  } else if (constraints.crossAxisExtent > 750) {
                    crossAxisCount = 3;
                  }

                  return SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.88,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final eq = filteredList[index];
                        return EquipmentCard(
                          equipment: eq,
                          isOwnerView: true,
                          onTap: () => _openEditEquipment(eq),
                          onEdit: () => _openEditEquipment(eq),
                          onToggleAvailability: (val) => _handleToggleAvailability(eq, val),
                          onDelete: () => _handleDeleteEquipment(eq),
                        );
                      },
                      childCount: filteredList.length,
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
