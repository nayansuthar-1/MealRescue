/// **Services Layer – Location Service**
///
/// Encapsulates all location logic: permissions, GPS, reverse geocoding,
/// and distance calculation. No UI code here — clean architecture.
///
/// Uses:
///   - [Geolocator] for GPS position and distance calculation
///   - [geocoding] for reverse geocoding (coords → address)
///   - [permission_handler] for runtime permission requests
library;

import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

/// Centralized location service — inject via Riverpod, never call from UI directly.
class LocationService {
  // ── Permission Handling ────────────────────────────────────────────

  /// Check and request location permission.
  ///
  /// Returns `true` if permission is granted, `false` otherwise.
  /// Handles: disabled service, denied, permanently denied cases.
  Future<bool> checkAndRequestPermission() async {
    // 1. Check if location services are enabled on the device
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    // 2. Check current permission status
    var permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      // Request permission from user
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      // User permanently denied — they must enable from app settings
      return false;
    }

    return true;
  }

  // ── GPS Position ───────────────────────────────────────────────────

  /// Get the current GPS position.
  ///
  /// Returns `null` if permission is not granted or location unavailable.
  Future<Position?> getCurrentPosition() async {
    try {
      final hasPermission = await checkAndRequestPermission();
      if (!hasPermission) return null;

      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } catch (e) {
      return null;
    }
  }

  /// Get a stream of GPS position updates.
  Stream<Position> getPositionStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10, // Update every 10 meters
      ),
    );
  }

  // ── Reverse Geocoding ──────────────────────────────────────────────

  /// Convert GPS coordinates to a human-readable address string.
  ///
  /// Returns a formatted address like "MG Road, Bangalore, India"
  /// or a lat/lng fallback if geocoding fails.
  Future<String> getAddressFromCoords(double lat, double lng) async {
    try {
      final placemarks = await placemarkFromCoordinates(lat, lng);
      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        // Build a clean address string from available components
        final parts = <String>[
          if (p.street != null && p.street!.isNotEmpty) p.street!,
          if (p.subLocality != null && p.subLocality!.isNotEmpty) p.subLocality!,
          if (p.locality != null && p.locality!.isNotEmpty) p.locality!,
          if (p.administrativeArea != null && p.administrativeArea!.isNotEmpty)
            p.administrativeArea!,
        ];
        if (parts.isNotEmpty) return parts.join(', ');
      }
      return '$lat, $lng';
    } catch (e) {
      return '$lat, $lng';
    }
  }

  // ── Distance Calculation ───────────────────────────────────────────

  /// Calculate distance in kilometers between two GPS coordinates.
  ///
  /// Uses Geolocator's built-in Haversine formula implementation.
  double distanceInKm({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
  }) {
    final meters = Geolocator.distanceBetween(fromLat, fromLng, toLat, toLng);
    return meters / 1000.0;
  }
}
