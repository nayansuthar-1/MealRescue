/// **Services Layer – Smart Matching Engine (Phase 5)**
///
/// Weighted scoring algorithm that ranks NGOs for each donation.
///
/// Score = weighted sum of:
///   - Distance (30%) — closer is better
///   - Urgency  (25%) — urgent donations get priority-matched
///   - Capacity (20%) — NGOs with remaining capacity score higher
///   - Food preference (15%) — preference match boosts score
///   - Reliability (10%) — NGOs with higher completion rate score higher
///
/// All scores are normalized to 0.0–1.0 before weighting.
/// Weights are configurable for future tuning / ML replacement.
library;

import 'package:geolocator/geolocator.dart';

import 'package:meal_rescue/features/auth/domain/entities/user_entity.dart';
import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';
import 'package:meal_rescue/features/donation/domain/matching_engine.dart';

/// Configurable weights for the scoring formula.
class MatchingWeights {
  final double distance;
  final double urgency;
  final double capacity;
  final double preference;
  final double reliability;

  const MatchingWeights({
    this.distance = 0.30,
    this.urgency = 0.25,
    this.capacity = 0.20,
    this.preference = 0.15,
    this.reliability = 0.10,
  });
}

/// Concrete implementation of [MatchingEngine] using weighted scoring.
class SmartMatchingEngine implements MatchingEngine {
  /// Scoring weights — configurable for tuning.
  final MatchingWeights weights;

  /// Maximum radius in km to consider an NGO eligible.
  final double maxRadiusKm;

  const SmartMatchingEngine({
    this.weights = const MatchingWeights(),
    this.maxRadiusKm = 20.0,
  });

  @override
  Future<List<NgoMatchScore>> rankNgos({
    required DonationEntity donation,
    required List<UserEntity> candidates,
  }) async {
    // Only consider NGOs with GPS coordinates and within max radius
    if (!donation.hasCoordinates) return [];

    final scores = <NgoMatchScore>[];

    for (final ngo in candidates) {
      if (!ngo.hasCoordinates || !ngo.isNgo) continue;

      // Calculate distance
      final distKm = _distanceKm(
        donation.latitude!,
        donation.longitude!,
        ngo.latitude!,
        ngo.longitude!,
      );

      // Skip NGOs outside the max radius
      if (distKm > maxRadiusKm) continue;

      // ── Component Scores (all normalized 0.0–1.0) ─────────────

      // 1. Distance score: closer = higher score
      //    0 km → 1.0, maxRadiusKm → 0.0
      final distanceScore = 1.0 - (distKm / maxRadiusKm).clamp(0.0, 1.0);

      // 2. Urgency score: how well this NGO matches urgency needs
      //    High urgency donations prefer NGOs with remaining capacity
      final urgencyScore = _urgencyScore(donation, ngo);

      // 3. Capacity score: remaining capacity ratio
      final capacityScore = ngo.capacityPerDay > 0
          ? (ngo.remainingCapacity / ngo.capacityPerDay).clamp(0.0, 1.0)
          : 0.0;

      // 4. Food preference match
      final preferenceScore = _preferenceScore(donation, ngo);

      // 5. Reliability score (already 0-1)
      final reliabilityScore = ngo.reliabilityScore.clamp(0.0, 1.0);

      // ── Weighted Total ────────────────────────────────────────

      final totalScore = (weights.distance * distanceScore) +
          (weights.urgency * urgencyScore) +
          (weights.capacity * capacityScore) +
          (weights.preference * preferenceScore) +
          (weights.reliability * reliabilityScore);

      scores.add(NgoMatchScore(
        ngo: ngo,
        score: totalScore.clamp(0.0, 1.0),
        breakdown: {
          'distance': distanceScore,
          'urgency': urgencyScore,
          'capacity': capacityScore,
          'preference': preferenceScore,
          'reliability': reliabilityScore,
          'distanceKm': distKm,
        },
      ));
    }

    // Sort descending by score
    scores.sort((a, b) => b.score.compareTo(a.score));
    return scores;
  }

  // ── Private Scoring Helpers ──────────────────────────────────────

  /// Calculate urgency score based on donation urgency and NGO capacity.
  double _urgencyScore(DonationEntity donation, UserEntity ngo) {
    double base = 0.5;

    // Urgency level multiplier
    switch (donation.urgencyLevel) {
      case 'high':
        base = 1.0;
        break;
      case 'medium':
        base = 0.6;
        break;
      case 'low':
        base = 0.3;
        break;
    }

    // If donation is near expiry, boost urgency score for NGOs with capacity
    final hoursLeft = donation.hoursUntilExpiry;
    if (hoursLeft != null && hoursLeft < 4 && ngo.hasCapacity) {
      base = (base + 0.3).clamp(0.0, 1.0);
    }

    return base;
  }

  /// Calculate preference match score.
  double _preferenceScore(DonationEntity donation, UserEntity ngo) {
    if (ngo.preferredFoodCategories.isEmpty) {
      // No preferences set — neutral score
      return 0.5;
    }

    // Perfect match: category is in preferences
    if (ngo.preferredFoodCategories.contains(donation.foodCategory)) {
      return 1.0;
    }

    // No match
    return 0.1;
  }

  /// Distance in km between two GPS coordinates using Haversine.
  double _distanceKm(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    return Geolocator.distanceBetween(lat1, lng1, lat2, lng2) / 1000.0;
  }

  // ── Reliability Score Updates ────────────────────────────────────

  /// Calculate new reliability score after a successful completion.
  /// Small increment towards 1.0.
  static double incrementReliability(double current) {
    return (current + 0.05).clamp(0.0, 1.0);
  }

  /// Calculate new reliability score after a failed/missed donation.
  /// Small penalty towards 0.0.
  static double decrementReliability(double current) {
    return (current - 0.1).clamp(0.0, 1.0);
  }
}
