/// **Presentation Layer – Report Providers**
///
/// Exposes report-related actions to the UI.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meal_rescue/features/auth/domain/entities/user_entity.dart';
import 'package:meal_rescue/services/service_providers.dart';

// ── Submit Report Action ─────────────────────────────────────────────

final submitReportProvider =
    StateNotifierProvider<SubmitReportNotifier, AsyncValue<void>>((ref) {
  return SubmitReportNotifier(ref);
});

class SubmitReportNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref _ref;
  SubmitReportNotifier(this._ref) : super(const AsyncValue.data(null));

  /// Submits a user report to Firestore.
  Future<bool> submit({
    required String reportedBy,
    required String reportedUser,
    required String donationId,
    required String reason,
  }) async {
    state = const AsyncValue.loading();
    try {
      final repo = _ref.read(reportRepositoryProvider);
      await repo.createReport(
        reportedBy: reportedBy,
        reportedUser: reportedUser,
        donationId: donationId,
        reason: reason,
      );

      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

// ── User Fetcher (For Details Screens) ───────────────────────────────

/// Fetches a UserEntity by their ID to display details (e.g., NGO for a Donor).
final userDetailsProvider =
    FutureProvider.autoDispose.family<UserEntity?, String>((ref, userId) async {
  try {
    final doc = await FirebaseFirestore.instance.collection('users').doc(userId).get();
    if (!doc.exists || doc.data() == null) return null;
    
    final data = doc.data()!;
    return UserEntity(
      id: doc.id,
      name: data['name'] as String? ?? 'Unknown User',
      email: data['email'] as String? ?? 'No email',
      mobileNumber: data['mobileNumber'] as String?,
      role: data['role'] as String? ?? 'donor',
      capacityPerDay: (data['capacityPerDay'] as num?)?.toInt() ?? 10,
      acceptedTodayCount: (data['acceptedTodayCount'] as num?)?.toInt() ?? 0,
      reliabilityScore: (data['reliabilityScore'] as num?)?.toDouble() ?? 0.5,
      totalAccepted: (data['totalAccepted'] as num?)?.toInt() ?? 0,
      totalCompleted: (data['totalCompleted'] as num?)?.toInt() ?? 0,
      photoUrl: data['photoUrl'] as String?,
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      isSuspended: data['isSuspended'] as bool? ?? false,
      isApproved: data['isApproved'] as bool? ?? true,
      ratingSum: (data['ratingSum'] as num?)?.toDouble() ?? 0.0,
      ratingCount: (data['ratingCount'] as num?)?.toInt() ?? 0,
    );
  } catch (e) {
    return null;
  }
});
