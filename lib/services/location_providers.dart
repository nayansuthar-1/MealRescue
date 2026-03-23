/// **Services Layer – Location Providers (Riverpod)**
///
/// Exposes location-related state to the UI through Riverpod providers.
/// All location logic is delegated to [LocationService].
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import 'package:meal_rescue/services/location_service.dart';

// ── Location service singleton ───────────────────────────────────────

/// Provides a single instance of [LocationService] across the app.
final locationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

// ── Current GPS position ─────────────────────────────────────────────

/// Watches the user's current GPS position (real-time).
final currentLocationProvider = StreamProvider<Position?>((ref) async* {
  final service = ref.read(locationServiceProvider);
  
  // 1. Ensure permission first
  final hasPermission = await service.checkAndRequestPermission();
  if (!hasPermission) {
    yield null;
    return;
  }

  // 2. Yield initial position
  final initial = await service.getCurrentPosition();
  yield initial;

  // 3. Listen to stream
  yield* service.getPositionStream();
});
