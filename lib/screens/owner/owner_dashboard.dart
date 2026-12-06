import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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

  int _currentIndex = 0;
  String _selectedCategoryFilter = 'All';
  StreamSubscription<List<BookingModel>>? _bookingAlertSub;
  final Set<String> _knownBookingIds = {};
  bool _initialBookingsLoaded = false;
  bool _smsRelayEnabled = SmsService.isRelayActive;

  @override
  void initState() {
    super.initState();
    _startIncomingBookingListener();
    _autoStartRelayIfPermitted();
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
                          onTap: () {},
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
