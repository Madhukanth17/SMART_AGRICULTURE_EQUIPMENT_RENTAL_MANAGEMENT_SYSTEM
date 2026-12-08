import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../models/equipment_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/location_service.dart';
import '../../services/language_service.dart';
import '../../widgets/equipment_card.dart';
import '../auth/login_screen.dart';
import '../owner/owner_dashboard.dart';
import 'equipment_detail_screen.dart';
import 'ai_advisor_screen.dart';
import 'farmer_bookings_screen.dart';
import 'farmer_profile_screen.dart';
import 'crop_acre_estimator_screen.dart';

class FarmerDashboard extends StatefulWidget {
  const FarmerDashboard({Key? key}) : super(key: key);

  @override
  State<FarmerDashboard> createState() => _FarmerDashboardState();
}

class _FarmerDashboardState extends State<FarmerDashboard> {
  final _authService = AuthService();
  final _firestoreService = FirestoreService();
  final _locationService = LocationService();
  final _searchController = TextEditingController();

  int _currentIndex = 0;
  String _selectedCategory = 'All';
  String _searchQuery = '';

  // Real GPS location & radius filter state
  Position? _currentPosition;
  String _locationAreaName = 'Detecting real-time location...';
  bool _filterNearby10Km = false;
  bool _isLocating = true;
  bool _isApproximateFix = false;
  StreamSubscription<Position>? _positionStreamSub;
  final Map<String, LocationPlace?> _resolvedEquipmentPlaces = {};
  final Set<String> _resolvingAddresses = {};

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

  @override
  void initState() {
    super.initState();
    final savedUser = AuthService.currentUser;
    if (savedUser != null &&
        savedUser.location.trim().isNotEmpty &&
        savedUser.latitude != null &&
        savedUser.longitude != null) {
      _currentPosition = Position(
        latitude: savedUser.latitude!,
        longitude: savedUser.longitude!,
        timestamp: DateTime.now(),
        accuracy: 10,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
      _locationAreaName = savedUser.location;
    }

    // Always detect real-time location on startup and subscribe to live movement updates
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _requestUserLocation(forceFresh: true);
      _startRealtimeLocationStream();
    });
  }

  void _startRealtimeLocationStream() {
    _positionStreamSub?.cancel();
    _positionStreamSub = _locationService.getRealtimePositionStream().listen(
      (pos) async {
        final placeName = await _locationService.getPlaceNameFromCoordinates(
          pos.latitude,
          pos.longitude,
        );
        if (!mounted) return;
        final isApprox = LocationService.isApproximateLocation(pos);
        setState(() {
          _currentPosition = pos;
          _locationAreaName = placeName;
          _isLocating = false;
          _isApproximateFix = isApprox;
        });
        _authService.updateProfile(
          fullName: AuthService.currentUser?.fullName ?? 'MADHUKANTH',
          profileImageUrl: AuthService.currentUser?.profileImageUrl,
          location: placeName,
          latitude: pos.latitude,
          longitude: pos.longitude,
        );
      },
      onError: (_) {},
    );
  }

  void _ensureEquipmentPlaceResolved(String address) {
    final key = address.trim().toLowerCase();
    if (key.length < 2 ||
        _resolvedEquipmentPlaces.containsKey(key) ||
        _resolvingAddresses.contains(key)) {
      return;
    }
    _resolvingAddresses.add(key);
    _locationService
        .geocodeAddress(
          address,
          nearLat: _currentPosition?.latitude,
          nearLon: _currentPosition?.longitude,
        )
        .then((place) {
      _resolvingAddresses.remove(key);
      if (!mounted) return;
      setState(() {
        _resolvedEquipmentPlaces[key] = place;
      });
    });
  }

  double? _computeEquipmentDistanceKm(EquipmentModel eq) {
    if (_currentPosition == null) return null;

    double? targetLat = eq.latitude;
    double? targetLon = eq.longitude;

    final locKey = eq.location.trim().toLowerCase();
    if (locKey.length >= 2) {
      _ensureEquipmentPlaceResolved(eq.location);
      final resolved = _resolvedEquipmentPlaces[locKey];
      if (resolved != null) {
        if (targetLat == null || targetLon == null) {
          targetLat = resolved.latitude;
          targetLon = resolved.longitude;
        } else {
          // If stored coords differ > 15 km from the typed address (e.g. saved with stale IP coords),
          // prefer the actual geocoded address coordinates.
          final storedVsAddressKm = LocationService.calculateDistanceInKm(
            startLatitude: targetLat,
            startLongitude: targetLon,
            endLatitude: resolved.latitude,
            endLongitude: resolved.longitude,
          );
          if (storedVsAddressKm > 15.0) {
            targetLat = resolved.latitude;
            targetLon = resolved.longitude;
          }
        }
      }
    }

    if (targetLat == null || targetLon == null) return null;
    return LocationService.calculateDistanceInKm(
      startLatitude: _currentPosition!.latitude,
      startLongitude: _currentPosition!.longitude,
      endLatitude: targetLat,
      endLongitude: targetLon,
    );
  }

  @override
  void dispose() {
    _positionStreamSub?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _requestUserLocation({
    bool showFeedback = false,
    bool forceFresh = false,
  }) async {
    setState(() {
      _isLocating = true;
      if (_locationAreaName == 'Select Location' || _locationAreaName.isEmpty) {
        _locationAreaName = 'Detecting location...';
      }
    });

    try {
      final pos = await _locationService.getCurrentLocation(forceFresh: forceFresh);
      final isApprox = LocationService.isApproximateLocation(pos);
      final placeName = await _locationService.getPlaceNameFromCoordinates(
        pos.latitude,
        pos.longitude,
      );

      if (!mounted) return;
      setState(() {
        _currentPosition = pos;
        _locationAreaName = placeName;
        _isLocating = false;
        _isApproximateFix = isApprox;
      });

      // Always keep current live location synced to profile so distances stay accurate
      _authService.updateProfile(
        fullName: AuthService.currentUser?.fullName ?? 'MADHUKANTH',
        profileImageUrl: AuthService.currentUser?.profileImageUrl,
        location: placeName,
        latitude: pos.latitude,
        longitude: pos.longitude,
      );

      if (showFeedback && mounted) {
        if (isApprox || kIsWeb) {
          final accuracyText = LocationService.formatAccuracy(pos);
          final notice =
              'Network/IP location detected: $placeName ($accuracyText). '
              '${kIsWeb ? 'Browsers without GPS estimate from ISP/Wi-Fi. ' : 'No strong GPS signal indoors. '}'
              'Search & select your exact town below if this is not your area.';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(notice),
              backgroundColor: Colors.orange[800],
              duration: const Duration(seconds: 4),
              action: SnackBarAction(
                label: 'Change',
                textColor: Colors.white,
                onPressed: () => _showLocationPickerModal(initialNotice: notice),
              ),
            ),
          );
          if (isApprox) {
            _showLocationPickerModal(initialNotice: notice);
          }
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Live GPS updated: $placeName (${LocationService.formatAccuracy(pos)})'),
              backgroundColor: const Color(0xFF2E7D32),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (_currentPosition == null) {
          _locationAreaName = 'Select Location';
        }
        _isLocating = false;
      });
      if (showFeedback) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: Colors.orange[800],
            duration: const Duration(seconds: 3),
          ),
        );
        _showLocationPickerModal(initialNotice: e.toString());
      }
    }
  }

  void _setSelectedLocation({
    required String areaName,
    required double latitude,
    required double longitude,
  }) {
    setState(() {
      _currentPosition = Position(
        latitude: latitude,
        longitude: longitude,
        timestamp: DateTime.now(),
        accuracy: 10,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
      _locationAreaName = areaName;
      _isLocating = false;
      _isApproximateFix = false;
    });
    _authService.updateProfile(
      fullName: AuthService.currentUser?.fullName ?? 'MADHUKANTH',
      profileImageUrl: AuthService.currentUser?.profileImageUrl,
      location: areaName,
      latitude: latitude,
      longitude: longitude,
    );
  }

  void _showLocationPickerModal({String? initialNotice}) {
    final searchCtrl = TextEditingController();
    List<LocationPlace> searchResults = [];
    bool isSearching = false;
    bool hasSearched = false;
    Timer? debounce;

    const popularCities = [
      LocationPlace(displayName: 'Katpadi, Vellore', subtitle: 'Tamil Nadu', latitude: 12.9698, longitude: 79.1559),
      LocationPlace(displayName: 'Vellore, Tamil Nadu', subtitle: 'Tamil Nadu', latitude: 12.9165, longitude: 79.1325),
      LocationPlace(displayName: 'Chennai, Tamil Nadu', subtitle: 'Tamil Nadu', latitude: 13.0827, longitude: 80.2707),
      LocationPlace(displayName: 'Coimbatore, Tamil Nadu', subtitle: 'Tamil Nadu', latitude: 11.0168, longitude: 76.9558),
      LocationPlace(displayName: 'Salem, Tamil Nadu', subtitle: 'Tamil Nadu', latitude: 11.6643, longitude: 78.1460),
      LocationPlace(displayName: 'Erode, Tamil Nadu', subtitle: 'Tamil Nadu', latitude: 11.3410, longitude: 77.7172),
      LocationPlace(displayName: 'Madurai, Tamil Nadu', subtitle: 'Tamil Nadu', latitude: 9.9252, longitude: 78.1198),
      LocationPlace(displayName: 'Bengaluru, Karnataka', subtitle: 'Karnataka', latitude: 12.9716, longitude: 77.5946),
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            Future<void> runSearch(String query) async {
              if (query.trim().length < 2) {
                setModalState(() {
                  searchResults = [];
                  isSearching = false;
                  hasSearched = false;
                });
                return;
              }
              setModalState(() {
                isSearching = true;
                hasSearched = true;
              });
              final results = await _locationService.searchPlaces(query);
              if (!modalCtx.mounted) return;
              setModalState(() {
                searchResults = results;
                isSearching = false;
              });
            }

            final warningBanner = initialNotice ??
                (_isApproximateFix && _currentPosition != null
                    ? 'Detected via network/IP (${LocationService.formatAccuracy(_currentPosition!)}). '
                        'Search and select your exact town below for accurate distance.'
                    : null);

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(modalCtx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Select Farm Location',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1B5E20),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            debounce?.cancel();
                            Navigator.pop(ctx);
                          },
                        ),
                      ],
                    ),
                    Text(
                      _currentPosition != null
                          ? 'Active: $_locationAreaName (${_currentPosition!.latitude.toStringAsFixed(4)}° N, ${_currentPosition!.longitude.toStringAsFixed(4)}° E • ${LocationService.formatAccuracy(_currentPosition!)})'
                          : 'No location set yet',
                      style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                    ),
                    if (warningBanner != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF8E1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFFB300)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.info_outline, size: 18, color: Color(0xFFE65100)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                warningBanner,
                                style: const TextStyle(fontSize: 11.5, color: Color(0xFF5D4037)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),

                    // Live-search Village / City Input
                    TextField(
                      controller: searchCtrl,
                      onChanged: (val) {
                        debounce?.cancel();
                        debounce = Timer(const Duration(milliseconds: 350), () {
                          runSearch(val);
                        });
                      },
                      onSubmitted: runSearch,
                      decoration: InputDecoration(
                        hintText: 'Type your village, town, or city...',
                        prefixIcon: const Icon(Icons.search, color: Color(0xFF1B5E20)),
                        suffixIcon: IconButton(
                          icon: isSearching
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.arrow_forward_rounded, color: Color(0xFF1B5E20)),
                          onPressed: () => runSearch(searchCtrl.text),
                        ),
                        filled: true,
                        fillColor: const Color(0xFFF4F7F3),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),

                    if (searchResults.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ...searchResults.map(
                        (place) => ListTile(
                          dense: true,
                          leading: const Icon(Icons.location_on, color: Color(0xFF1B5E20), size: 20),
                          title: Text(place.displayName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          subtitle: Text(
                            place.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                          onTap: () {
                            debounce?.cancel();
                            Navigator.pop(ctx);
                            _setSelectedLocation(
                              areaName: place.displayName,
                              latitude: place.latitude,
                              longitude: place.longitude,
                            );
                          },
                        ),
                      ),
                    ] else if (hasSearched && !isSearching) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          'No matching places found. Try entering a nearby town or district.',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ),
                    ],

                    const Divider(height: 20),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: Color(0xFFE8F5E9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.my_location, color: Color(0xFF2E7D32)),
                      ),
                      title: const Text(
                        'Use Current GPS Location',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      subtitle: const Text(
                        kIsWeb
                            ? 'Uses browser location (note: desktop browsers approximate via Wi-Fi/ISP)'
                            : 'Detect fresh coordinates from device GPS',
                        style: TextStyle(fontSize: 11),
                      ),
                      onTap: () {
                        debounce?.cancel();
                        Navigator.pop(ctx);
                        _requestUserLocation(showFeedback: true, forceFresh: true);
                      },
                    ),
                    const Divider(height: 16),
                    const Text(
                      'Quick Select Towns:',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: popularCities.map((city) {
                        final selected = _locationAreaName == city.displayName;
                        return ActionChip(
                          avatar: Icon(
                            Icons.place,
                            size: 15,
                            color: selected ? Colors.white : const Color(0xFF1B5E20),
                          ),
                          label: Text(
                            city.displayName,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: selected ? Colors.white : const Color(0xFF1B5E20),
                            ),
                          ),
                          backgroundColor: selected ? const Color(0xFF1B5E20) : const Color(0xFFE8F5E9),
                          side: BorderSide.none,
                          onPressed: () {
                            debounce?.cancel();
                            Navigator.pop(ctx);
                            _setSelectedLocation(
                              areaName: city.displayName,
                              latitude: city.latitude,
                              longitude: city.longitude,
                            );
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _handleLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Logout', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Are you sure you want to log out of AgriRental?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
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

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: LanguageService.currentLanguage,
      builder: (context, lang, _) {
        return Scaffold(
          backgroundColor: const Color(0xFFF7F9F6),
          appBar: _buildSeniorAppBar(),
          body: IndexedStack(
            index: _currentIndex,
            children: [
              _buildHomeTab(),
              _buildMarketplaceTab(),
              AiAdvisorScreen(
                onSearchCategory: (category) {
                  setState(() {
                    _selectedCategory = category;
                    _currentIndex = 1; // Switches to Rentals tab
                  });
                },
              ),
              const FarmerBookingsScreen(),
              const FarmerProfileScreen(),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
            indicatorColor: const Color(0xFF1B5E20).withValues(alpha: 0.15),
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                selectedIcon: const Icon(Icons.home, color: Color(0xFF1B5E20)),
                label: LanguageService.tr('home'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.storefront_outlined),
                selectedIcon: const Icon(Icons.storefront, color: Color(0xFF1B5E20)),
                label: LanguageService.tr('rentals'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.psychology_outlined),
                selectedIcon: const Icon(Icons.psychology, color: Color(0xFF1B5E20)),
                label: LanguageService.tr('ai_advisor'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.receipt_long_outlined),
                selectedIcon: const Icon(Icons.receipt_long, color: Color(0xFF1B5E20)),
                label: LanguageService.tr('my_bookings'),
              ),
              NavigationDestination(
                icon: const Icon(Icons.person_outline),
                selectedIcon: const Icon(Icons.person, color: Color(0xFF1B5E20)),
                label: LanguageService.tr('profile'),
              ),
            ],
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildSeniorAppBar() {
    final rawName = AuthService.currentUser?.fullName.trim() ?? '';
    final farmerName = (rawName.isNotEmpty && rawName.toLowerCase() != 'kanth')
        ? rawName
        : 'MADHUKANTH';

    return AppBar(
      backgroundColor: const Color(0xFF1B5E20),
      foregroundColor: Colors.white,
      elevation: 0,
      titleSpacing: 16,
      toolbarHeight: 68,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: _showLocationPickerModal,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.near_me_rounded, size: 16, color: Color(0xFFF9A825)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      _locationAreaName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  if (_isLocating)
                    const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  else
                    const Icon(Icons.keyboard_arrow_down, size: 16, color: Colors.white70),
                ],
              ),
            ),
          ),
          Text(
            'Farmer: $farmerName • ${LanguageService.tr('pay_cash_before')}',
            style: const TextStyle(
              fontSize: 11,
              color: Colors.white70,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
      actions: [
        // Direct Top AppBar Profile Button
        InkWell(
          onTap: () => setState(() => _currentIndex = 4),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _currentIndex == 4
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
                  color: _currentIndex == 4 ? const Color(0xFF1B5E20) : Colors.white,
                ),
                const SizedBox(width: 4),
                Text(
                  'Profile',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: _currentIndex == 4 ? const Color(0xFF1B5E20) : Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
          child: ElevatedButton.icon(
            onPressed: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const OwnerDashboard()),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF9A825),
              foregroundColor: const Color(0xFF1B5E20),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            icon: const Icon(Icons.swap_horiz, size: 16, color: Color(0xFF1B5E20)),
            label: Text(
              LanguageService.tr('owner_view'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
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
    );
  }

  /// Dedicated Agricultural Home Page Tab
  Widget _buildHomeTab() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Quick Action Grid (4 Interactive Services)
              const Text(
                'Quick Services',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF1B5E20),
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isDesktop = constraints.maxWidth > 700;
                  return GridView.count(
                    crossAxisCount: isDesktop ? 4 : 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: isDesktop ? 1.35 : 1.25,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _buildQuickActionCard(
                        icon: Icons.storefront_rounded,
                        title: 'Rent Machinery',
                        subtitle: 'Tractors, Harvesters & Implements',
                        pillText: 'Browse Fleet',
                        pillColor: const Color(0xFFE8F5E9),
                        textColor: const Color(0xFF1B5E20),
                        iconBg: const Color(0xFF1B5E20),
                        onTap: () => setState(() => _currentIndex = 1),
                      ),
                      _buildQuickActionCard(
                        icon: Icons.calculate_rounded,
                        title: 'Acre & Diesel',
                        subtitle: 'Calculate rental cost for your field',
                        pillText: 'Estimator',
                        pillColor: const Color(0xFFFFF8E1),
                        textColor: const Color(0xFFE65100),
                        iconBg: const Color(0xFFF57F17),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const CropAcreEstimatorScreen()),
                          );
                        },
                      ),
                      _buildQuickActionCard(
                        icon: Icons.psychology_rounded,
                        title: 'AI Agro Advisor',
                        subtitle: 'Crop & machinery recommendations',
                        pillText: 'Assistant',
                        pillColor: const Color(0xFFE8EAF6),
                        textColor: const Color(0xFF283593),
                        iconBg: const Color(0xFF3F51B5),
                        onTap: () => setState(() => _currentIndex = 2),
                      ),
                      _buildQuickActionCard(
                        icon: Icons.receipt_long_rounded,
                        title: 'My Bookings',
                        subtitle: 'Rental receipts & booking status',
                        pillText: 'Pay Cash',
                        pillColor: const Color(0xFFE0F2F1),
                        textColor: const Color(0xFF00695C),
                        iconBg: const Color(0xFF00796B),
                        onTap: () => setState(() => _currentIndex = 3),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),

              // 2. Featured Machinery Spotlight
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      _currentPosition != null &&
                              _locationAreaName != 'Detecting location...' &&
                              _locationAreaName != 'Select Location'
                          ? 'Featured Machinery Near $_locationAreaName'
                          : 'Featured Machinery',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF1B5E20),
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() => _currentIndex = 1),
                    icon: const Text('View All', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    label: const Icon(Icons.arrow_forward_rounded, size: 16),
                    style: TextButton.styleFrom(foregroundColor: const Color(0xFF1B5E20)),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Machinery preview cards (real owner-added equipment only)
              StreamBuilder<List<EquipmentModel>>(
                stream: _firestoreService.getAvailableEquipmentStream(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: CircularProgressIndicator(color: Color(0xFF1B5E20))),
                    );
                  }

                  final list = snapshot.data ?? [];
                  if (list.isEmpty) {
                    return Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      child: const Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(
                          child: Text(
                            'No machinery listed by owners yet.',
                            style: TextStyle(fontSize: 13, color: Colors.grey, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    );
                  }

                  final featuredList = list.take(4).toList();

                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth > 700;
                      return GridView.builder(
                        itemCount: featuredList.length,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: isWide ? 2 : 1,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: isWide ? 2.6 : 2.7,
                        ),
                        itemBuilder: (ctx, idx) {
                          final item = featuredList[idx];
                          return _buildFeaturedMachineCard(item);
                        },
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String pillText,
    required Color pillColor,
    required Color textColor,
    required Color iconBg,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: Colors.white, size: 20),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: pillColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      pillText,
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: textColor),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Color(0xFF1B5E20)),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeaturedMachineCard(EquipmentModel eq) {
    final isAvailable = eq.isAvailable;
    final ColorFilter? imageColorFilter = isAvailable
        ? null
        : const ColorFilter.matrix(<double>[
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0,      0,      0,      1, 0,
          ]);

    return Card(
      elevation: isAvailable ? 1.5 : 0.5,
      color: isAvailable ? Colors.white : Colors.grey[200],
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isAvailable ? Colors.transparent : Colors.grey[400]!,
          width: isAvailable ? 0 : 1,
        ),
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => EquipmentDetailScreen(equipment: eq)),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: ColorFiltered(
                    colorFilter: imageColorFilter ??
                        const ColorFilter.mode(Colors.transparent, BlendMode.multiply),
                    child: Image.network(
                      eq.imageUrl.isNotEmpty ? eq.imageUrl : EquipmentModel.getDefaultImage(eq.type),
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: Colors.grey[200],
                        child: const Icon(Icons.agriculture, color: Color(0xFF1B5E20)),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      eq.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                        color: isAvailable ? const Color(0xFF1B5E20) : Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${eq.type} • ${eq.location}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '₹${eq.pricePerDay.toStringAsFixed(0)}/day',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                            color: isAvailable ? const Color(0xFF1B5E20) : Colors.grey[700],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: isAvailable ? const Color(0xFF1B5E20) : const Color(0xFFC62828),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            isAvailable ? 'Book' : 'Not Available',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10.5),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMarketplaceTab() {
    return Column(
      children: [
        // STABLE SEARCH & FILTERS HEADER (Kept OUTSIDE StreamBuilder so it NEVER blinks while typing!)
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                onChanged: (val) {
                  // Instant in-memory filter, no stream re-fetch or blinking
                  setState(() => _searchQuery = val);
                },
                decoration: InputDecoration(
                  hintText: LanguageService.tr('search_hint'),
                  hintStyle: TextStyle(color: Colors.grey[500], fontSize: 13),
                  prefixIcon: const Icon(Icons.search, color: Color(0xFF1B5E20), size: 22),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: const Color(0xFFF4F7F3),
                  contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Crop & Acre Rental Calculator Button
              InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CropAcreEstimatorScreen()),
                  );
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1B5E20), Color(0xFF2E7D32)],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calculate_rounded, color: Color(0xFFF9A825), size: 16),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Acre & Diesel Calculator',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11.5),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9A825),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Calculate',
                          style: TextStyle(color: Color(0xFF1B5E20), fontWeight: FontWeight.w900, fontSize: 10),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Quick Agricultural Search Tags
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildQuickSearchChip('Paddy Puddling'),
                    _buildQuickSearchChip('50HP Rotavator'),
                    _buildQuickSearchChip('Track Harvester'),
                    _buildQuickSearchChip('7.5HP Diesel Pump'),
                    _buildQuickSearchChip('Boom Sprayer'),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // Filter Row: 10 km Radius Switch + Horizontal Categories
              Row(
                children: [
                  InkWell(
                    onTap: () {
                      setState(() => _filterNearby10Km = !_filterNearby10Km);
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: _filterNearby10Km
                            ? const Color(0xFF1B5E20)
                            : const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _filterNearby10Km
                              ? const Color(0xFF1B5E20)
                              : const Color(0xFF2E7D32),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.radar,
                            size: 14,
                            color: _filterNearby10Km ? Colors.white : const Color(0xFF1B5E20),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            LanguageService.tr('within_10km'),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: _filterNearby10Km ? Colors.white : const Color(0xFF1B5E20),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  Expanded(
                    child: SizedBox(
                      height: 34,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _categories.length,
                        itemBuilder: (context, index) {
                          final cat = _categories[index];
                          final isSelected = _selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(cat),
                              selected: isSelected,
                              onSelected: (selected) {
                                setState(() => _selectedCategory = cat);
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
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // EQUIPMENT STREAM & GRID
        Expanded(
          child: StreamBuilder<List<EquipmentModel>>(
            stream: _firestoreService.getAvailableEquipmentStream(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: Color(0xFF1B5E20)),
                );
              }

              var equipmentList = snapshot.data ?? [];

              // Filter by category in memory (instant, zero flicker)
              if (_selectedCategory != 'All') {
                equipmentList = equipmentList
                    .where((item) => item.type.toLowerCase() == _selectedCategory.toLowerCase())
                    .toList();
              }

              // Calculate real-time distance in km from farmer's live GPS position
              final Map<String, double> distanceMap = {};
              if (_currentPosition != null) {
                for (final eq in equipmentList) {
                  final dist = _computeEquipmentDistanceKm(eq);
                  if (dist != null) {
                    distanceMap[eq.id] = dist;
                  }
                }
              }

              // Apply 10 km Radius filter if toggled
              if (_filterNearby10Km) {
                equipmentList = equipmentList.where((eq) {
                  final dist = distanceMap[eq.id];
                  return dist == null || dist <= 10.0;
                }).toList();
              }

              // INSTANT in-memory search filter (ZERO reload, ZERO blinking!)
              if (_searchQuery.trim().isNotEmpty) {
                final q = _searchQuery.toLowerCase().trim();
                equipmentList = equipmentList.where((item) {
                  return item.name.toLowerCase().contains(q) ||
                         item.type.toLowerCase().contains(q) ||
                         item.location.toLowerCase().contains(q) ||
                         item.description.toLowerCase().contains(q);
                }).toList();
              }

              // Sort: Available machines first, then nearest distance first
              equipmentList.sort((a, b) {
                if (a.isAvailable && !b.isAvailable) return -1;
                if (!a.isAvailable && b.isAvailable) return 1;
                final da = distanceMap[a.id] ?? double.infinity;
                final db = distanceMap[b.id] ?? double.infinity;
                return da.compareTo(db);
              });

              return CustomScrollView(
                slivers: [
                  // Section Header & Legend
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Text(
                                LanguageService.tr('available_machinery'),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF1B5E20),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1B5E20).withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${equipmentList.length} ${LanguageService.tr('units')}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF1B5E20),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF2E7D32))),
                              const SizedBox(width: 4),
                              Text(LanguageService.tr('color_live'), style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600)),
                              const SizedBox(width: 8),
                              Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.grey[500])),
                              const SizedBox(width: 4),
                              Text(LanguageService.tr('bw_standby'), style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 4-Column Responsive Grid View
                  if (equipmentList.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.search_off, size: 56, color: Colors.grey[400]),
                              const SizedBox(height: 12),
                              Text(
                                _searchQuery.isNotEmpty
                                    ? 'No equipment matching "$_searchQuery"'
                                    : _filterNearby10Km
                                        ? 'No equipment within 10 km radius'
                                        : 'No $_selectedCategory currently available',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Try clearing your search query or selecting "All" categories.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                              ),
                              const SizedBox(height: 14),
                              ElevatedButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _searchQuery = '';
                                    _filterNearby10Km = false;
                                    _selectedCategory = 'All';
                                  });
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1B5E20),
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('Reset All Filters'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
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
                                final eq = equipmentList[index];
                                final dist = distanceMap[eq.id];

                                return EquipmentCard(
                                  equipment: eq,
                                  distanceInKm: dist,
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => EquipmentDetailScreen(equipment: eq),
                                      ),
                                    );
                                  },
                                  onBookNow: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => EquipmentDetailScreen(equipment: eq),
                                      ),
                                    );
                                  },
                                );
                              },
                              childCount: equipmentList.length,
                            ),
                          );
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildQuickSearchChip(String label) {
    // Extract search query keyword
    String query = label;
    if (label.contains('Paddy')) query = 'Tractor';
    if (label.contains('Rotavator')) query = 'Rotavator';
    if (label.contains('Harvester')) query = 'Harvester';
    if (label.contains('Pump')) query = 'Water Pump';
    if (label.contains('Sprayer')) query = 'Sprayer';

    final isSelected = _searchQuery.toLowerCase() == query.toLowerCase();

    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ActionChip(
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.white : const Color(0xFF1B5E20),
          ),
        ),
        backgroundColor: isSelected ? const Color(0xFF1B5E20) : const Color(0xFFE8F5E9),
        side: BorderSide(color: isSelected ? const Color(0xFF1B5E20) : const Color(0xFFC8E6C9)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onPressed: () {
          _searchController.text = query;
          setState(() {
            _searchQuery = query;
            _selectedCategory = 'All';
          });
        },
      ),
    );
  }
}
