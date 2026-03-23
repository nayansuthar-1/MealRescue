/// **Services Layer – Matching Engine Providers (Phase 5)**
///
/// Riverpod providers for the AI matching engine.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:meal_rescue/features/auth/domain/entities/user_entity.dart';
import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';
import 'package:meal_rescue/features/donation/domain/matching_engine.dart';
import 'package:meal_rescue/services/matching_engine.dart';

/// Singleton provider for the [SmartMatchingEngine].
final matchingEngineProvider = Provider<SmartMatchingEngine>((ref) {
  return const SmartMatchingEngine();
});

/// Fetches all NGO users from Firestore (for matching).
final allNgosProvider = FutureProvider<List<UserEntity>>((ref) async {
  final snapshot = await FirebaseFirestore.instance
      .collection('users')
      .where('role', isEqualTo: 'ngo')
      .get();

  return snapshot.docs.map((doc) {
    final data = doc.data();
    return UserEntity(
      id: doc.id,
      name: data['name'] as String? ?? '',
      email: data['email'] as String? ?? '',
      role: data['role'] as String? ?? 'ngo',
      capacityPerDay: (data['capacityPerDay'] as num?)?.toInt() ?? 10,
      acceptedTodayCount: (data['acceptedTodayCount'] as num?)?.toInt() ?? 0,
      preferredFoodCategories:
          (data['preferredFoodCategories'] as List<dynamic>?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [],
      reliabilityScore: (data['reliabilityScore'] as num?)?.toDouble() ?? 0.5,
      totalAccepted: (data['totalAccepted'] as num?)?.toInt() ?? 0,
      totalCompleted: (data['totalCompleted'] as num?)?.toInt() ?? 0,
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      mobileNumber: data['mobileNumber'] as String?,
    );
  }).toList();
});

/// Ranks NGOs for a specific donation using the matching engine.
/// Usage: `ref.watch(recommendedNgosProvider(donation))`
final recommendedNgosProvider = FutureProvider.family<List<NgoMatchScore>, DonationEntity>(
  (ref, donation) async {
    final engine = ref.read(matchingEngineProvider);
    final ngos = await ref.read(allNgosProvider.future);
    return engine.rankNgos(donation: donation, candidates: ngos);
  },
);
