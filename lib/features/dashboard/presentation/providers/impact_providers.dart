import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:meal_rescue/features/auth/presentation/providers/auth_providers.dart';
import 'package:meal_rescue/features/donation/presentation/providers/donation_providers.dart';
import 'package:meal_rescue/core/constants/app_constants.dart';

class ImpactStats {
  final int userMeals;
  final int userDonations;
  final int userSecondaryMetric; // NGOs helped for donors, Communities for NGOs
  final int globalMeals;
  final int globalFoodSavedKg;
  final int globalActiveNgos;

  ImpactStats({
    required this.userMeals,
    required this.userDonations,
    required this.userSecondaryMetric,
    required this.globalMeals,
    required this.globalFoodSavedKg,
    required this.globalActiveNgos,
  });

  factory ImpactStats.empty() => ImpactStats(
    userMeals: 0,
    userDonations: 0,
    userSecondaryMetric: 0,
    globalMeals: 0,
    globalFoodSavedKg: 0,
    globalActiveNgos: 0,
  );
}

final impactStatsProvider = Provider.autoDispose<AsyncValue<ImpactStats>>((
  ref,
) {
  final user = ref.watch(currentUserProvider);
  final allDonationsAsync = ref.watch(allDonationsProvider);
  final totalNgosAsync = ref.watch(totalNgosCountProvider);

  if (user == null) return const AsyncValue.loading();

  return allDonationsAsync.when(
    loading: () => const AsyncValue.loading(),
    error: (e, st) => AsyncValue.error(e, st),
    data: (allDonations) {
      final isDonor = user.role == AppConstants.roleDonor;

      // Successful impact: Only count donations that reached people
      final successfulDonations = allDonations
          .where(
            (d) => d.status == 'completed' || d.status == 'pending_approval',
          )
          .toList();

      // Calculate Personal Stats
      final myImpactDonations = successfulDonations
          .where(
            (d) => isDonor ? d.donorId == user.id : d.acceptedBy == user.id,
          )
          .toList();

      int userMeals = 0;
      for (var d in myImpactDonations) {
        userMeals += _parseQuantityToMeals(d.quantity);
      }

      int userDonations = myImpactDonations.length;

      int userSecondaryMetric = 0;
      if (isDonor) {
        // NGOs helped (by my successful donations)
        userSecondaryMetric = myImpactDonations
            .map((d) => d.acceptedBy)
            .where((id) => id != null)
            .toSet()
            .length;
      } else {
        // For NGOs, total successful distributions
        userSecondaryMetric = myImpactDonations.length;
      }

      // Calculate Global Stats
      // COMMUNITY IMPACT: Strictly what was achieved platform-wide
      int globalMeals = 0;
      for (var d in successfulDonations) {
        globalMeals += _parseQuantityToMeals(d.quantity);
      }

      int globalFoodSavedKg = (globalMeals * 0.4).round();

      // Total NGO users registered
      int globalActiveNgos =
          totalNgosAsync.value ??
          allDonations
              .map((d) => d.acceptedBy)
              .where((id) => id != null)
              .toSet()
              .length;

      return AsyncValue.data(
        ImpactStats(
          userMeals: userMeals,
          userDonations: userDonations,
          userSecondaryMetric: userSecondaryMetric,
          globalMeals: globalMeals,
          globalFoodSavedKg: globalFoodSavedKg,
          globalActiveNgos: globalActiveNgos,
        ),
      );
    },
  );
});

final totalNgosCountProvider = FutureProvider<int>((ref) async {
  final snapshot = await FirebaseFirestore.instance
      .collection('users')
      .where('role', isEqualTo: AppConstants.roleNgo)
      .get();
  return snapshot.docs.length;
});

/// Best-effort parsing of quantity string (e.g. "Serves 15", "5 kg rice")
int _parseQuantityToMeals(String quantity) {
  try {
    // Extract first number found in string
    final regex = RegExp(r'(\d+)');
    final match = regex.firstMatch(quantity);
    if (match != null) {
      final val = int.parse(match.group(1)!);

      // If quantity contains "kg", assume 1kg = 4 meals roughly
      if (quantity.toLowerCase().contains('kg')) {
        return val * 4;
      }
      return val;
    }
  } catch (_) {}
  return 10; // Default estimate if unparseable
}
