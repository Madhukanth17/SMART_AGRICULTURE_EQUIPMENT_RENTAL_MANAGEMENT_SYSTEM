import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class LocationPlace {
  final String displayName;
  final String subtitle;
  final double latitude;
  final double longitude;

  const LocationPlace({
    required this.displayName,
    required this.subtitle,
    required this.latitude,
    required this.longitude,
  });
}

class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  /// Returns true when the position came from coarse IP / cell-tower estimation (> 500m accuracy)
  /// rather than an accurate GPS/Wi-Fi fix.
  static bool isApproximateLocation(Position position) {
    return position.accuracy > 500;
  }

  static String formatAccuracy(Position position) {
    if (position.accuracy <= 0) return 'Pinned';
    if (position.accuracy >= 1000) {
      return '±${(position.accuracy / 1000).toStringAsFixed(1)} km';
    }
    return '±${position.accuracy.round()} m';
  }

  /// Determine the current position of the device accurately across Android, Web, and Desktop.
  /// When [forceFresh] is true (explicit user tap), never falls back to stale cached positions.
  Future<Position> getCurrentLocation({bool forceFresh = false}) async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw 'Location services are disabled on your device. Please enable GPS in Settings.';
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw 'Location permission denied. Please allow location access.';
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw 'Location permission is permanently denied. Please enable it in App Settings.';
    }

    final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

    // 1. Try best-accuracy live GPS fix
    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
        timeLimit: const Duration(seconds: 12),
      );
    } catch (_) {}

    // 2. On Android, fallback to native LocationManager GPS provider (bypasses GMS FusedLocation errors)
    if (isAndroid) {
      try {
        return await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.best,
          forceAndroidLocationManager: true,
          timeLimit: const Duration(seconds: 12),
        );
      } catch (_) {}
    }

    // 3. Only if not explicitly forcing a fresh GPS fix, allow medium accuracy or recent cached position
    if (!forceFresh) {
      try {
        return await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.medium,
          timeLimit: const Duration(seconds: 8),
        );
      } catch (_) {}

      if (isAndroid) {
        final nativeLast = await Geolocator.getLastKnownPosition(
          forceAndroidLocationManager: true,
        );
        if (nativeLast != null &&
            DateTime.now().difference(nativeLast.timestamp).inMinutes < 30) {
          return nativeLast;
        }
      }

      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null &&
          DateTime.now().difference(lastKnown.timestamp).inMinutes < 30) {
        return lastKnown;
      }
    }

    throw 'Unable to get a live GPS fix. Please search and select your village or city manually.';
  }

  /// Reverse-geocode latitude & longitude into a clean, readable Locality / City name.
  Future<String> getPlaceNameFromCoordinates(double lat, double lon) async {
    // Primary: OpenStreetMap Nominatim (zoom=18 gives exact neighbourhood/village/city details)
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=$lat&lon=$lon&zoom=18&addressdetails=1&accept-language=en',
      );
      final response = await http
          .get(uri, headers: {'User-Agent': 'AgriRentalApp/1.0'})
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final address = data['address'] as Map<String, dynamic>?;
        if (address != null) {
          final area = address['suburb'] ??
              address['village'] ??
              address['town'] ??
              address['neighbourhood'] ??
              address['hamlet'] ??
              address['city_district'];
          final city = address['city'] ??
              address['town'] ??
              address['state_district'] ??
              address['county'] ??
              address['state'];
          final state = address['state'];

          if (area != null && city != null && area.toString() != city.toString()) {
            return '$area, $city';
          }
          if (city != null && state != null && city.toString() != state.toString()) {
            return '$city, $state';
          }
          if (city != null) return city.toString();
          if (area != null) return area.toString();
        }
        final name = data['name']?.toString();
        if (name != null && name.isNotEmpty) return name;
      }
    } catch (_) {}

    // Secondary: BigDataCloud free reverse geocoding API
    try {
      final uri = Uri.parse(
        'https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=$lat&longitude=$lon&localityLanguage=en',
      );
      final response = await http.get(uri).timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final locality = data['locality']?.toString() ?? '';
        final city = data['city']?.toString() ?? '';
        final principal = data['principalSubdivision']?.toString() ?? '';

        if (locality.isNotEmpty && city.isNotEmpty && locality != city) {
          return '$locality, $city';
        }
        if (city.isNotEmpty && principal.isNotEmpty) {
          return '$city, $principal';
        }
        if (locality.isNotEmpty) return locality;
        if (city.isNotEmpty) return city;
      }
    } catch (_) {}

    return '${lat.toStringAsFixed(4)}° N, ${lon.toStringAsFixed(4)}° E';
  }

  static final Map<String, LocationPlace?> _geocodeCache = {};

  /// Stream real-time position updates as device moves or GPS accuracy improves
  Stream<Position> getRealtimePositionStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 50,
      ),
    );
  }

  /// Forward-geocode a village, town, or city search query into real coordinates.
  Future<List<LocationPlace>> searchPlaces(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return [];

    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search?format=jsonv2&q=${Uri.encodeComponent(trimmed)}&limit=6&addressdetails=1&accept-language=en',
      );
      final response = await http
          .get(uri, headers: {'User-Agent': 'AgriRentalApp/1.0'})
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final list = jsonDecode(response.body) as List<dynamic>;
        return list.map((item) {
          final map = item as Map<String, dynamic>;
          final address = map['address'] as Map<String, dynamic>? ?? {};
          final primary = address['village'] ??
              address['town'] ??
              address['suburb'] ??
              address['city'] ??
              map['name'] ??
              trimmed;
          final secondary = address['city'] ??
              address['state_district'] ??
              address['state'] ??
              address['country'] ??
              '';
          final shortLabel = (secondary.toString().isNotEmpty &&
                  secondary.toString() != primary.toString())
              ? '$primary, $secondary'
              : primary.toString();

          return LocationPlace(
            displayName: shortLabel,
            subtitle: map['display_name']?.toString() ?? shortLabel,
            latitude: double.tryParse(map['lat']?.toString() ?? '') ?? 0.0,
            longitude: double.tryParse(map['lon']?.toString() ?? '') ?? 0.0,
          );
        }).where((p) => p.latitude != 0.0 || p.longitude != 0.0).toList();
      }
    } catch (_) {}

    return [];
  }

  /// Best-effort cached forward-geocoding for equipment addresses like "Dibbur,karnataka"
  /// When [nearLat] and [nearLon] are provided, prefers the closest matching town/village.
  Future<LocationPlace?> geocodeAddress(
    String rawAddress, {
    double? nearLat,
    double? nearLon,
  }) async {
    final normalized = rawAddress.trim().toLowerCase();
    if (normalized.length < 2) return null;
    if (_geocodeCache.containsKey(normalized)) {
      return _geocodeCache[normalized];
    }

    final parts = rawAddress
        .split(',')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    final candidates = <String>[
      rawAddress.trim(),
      if (parts.length > 1) parts.join(', '),
      if (parts.length >= 2) '${parts.first}, ${parts.last}',
      if (parts.isNotEmpty) '${parts.first}, Karnataka, India',
      if (parts.isNotEmpty) '${parts.first}, India',
    ];

    for (final q in candidates.toSet()) {
      final results = await searchPlaces(q);
      if (results.isNotEmpty) {
        LocationPlace chosen = results.first;
        if (nearLat != null && nearLon != null && results.length > 1) {
          results.sort((a, b) {
            final da = calculateDistanceInKm(
              startLatitude: nearLat,
              startLongitude: nearLon,
              endLatitude: a.latitude,
              endLongitude: a.longitude,
            );
            final db = calculateDistanceInKm(
              startLatitude: nearLat,
              startLongitude: nearLon,
              endLatitude: b.latitude,
              endLongitude: b.longitude,
            );
            return da.compareTo(db);
          });
          chosen = results.first;
        }
        _geocodeCache[normalized] = chosen;
        return chosen;
      }
    }

    _geocodeCache[normalized] = null;
    return null;
  }

  /// Format position into a readable string
  static String formatCoordinates(Position position) {
    return '${position.latitude.toStringAsFixed(4)}° N, ${position.longitude.toStringAsFixed(4)}° E';
  }

  /// Calculate distance in kilometers between two GPS coordinates using Haversine formula
  static double calculateDistanceInKm({
    required double startLatitude,
    required double startLongitude,
    required double endLatitude,
    required double endLongitude,
  }) {
    final distanceInMeters = Geolocator.distanceBetween(
      startLatitude,
      startLongitude,
      endLatitude,
      endLongitude,
    );
    return distanceInMeters / 1000.0;
  }
}
