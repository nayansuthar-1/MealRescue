/// **Domain Layer – Matching Engine Contract (Phase 5)**
///
/// Abstract contract for the AI matching engine.
/// Defines WHAT matching does without specifying HOW.
///
/// Future implementations can swap in:
///   - Firebase ML
///   - Google Vertex AI
///   - External ML model
/// as long as they implement this interface.
library;

import 'package:meal_rescue/features/auth/domain/entities/user_entity.dart';
import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';

/// Result of scoring an NGO against a donation.
class NgoMatchScore {
  /// The NGO user entity.
  final UserEntity ngo;

  /// Overall match score (0.0 to 1.0, higher = better match).
  final double score;

  /// Breakdown of individual score components for transparency.
  final Map<String, double> breakdown;

  const NgoMatchScore({
    required this.ngo,
    required this.score,
    this.breakdown = const {},
  });

  @override
  String toString() =>
      'NgoMatchScore(ngo: ${ngo.name}, score: ${score.toStringAsFixed(3)})';
}

/// Contract for the matching engine.
/// Implementations must provide a scoring algorithm.
abstract class MatchingEngine {
  /// Score and rank all candidate NGOs for a given donation.
  ///
  /// Returns a list of [NgoMatchScore] sorted descending by score.
  /// [donation] – the donation to match.
  /// [candidates] – list of NGO users to evaluate.
  /// [donationLat] / [donationLng] – donation GPS (for distance calc).
  Future<List<NgoMatchScore>> rankNgos({
    required DonationEntity donation,
    required List<UserEntity> candidates,
  });
}
