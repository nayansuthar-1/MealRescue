/// **Presentation Layer – Donation Providers (Phase 5)**
///
/// Exposes donation-related state to the UI through Riverpod providers.
/// All data mutations go through the repository.
///
/// Phase 5: After creating a donation, runs AI matching to find top NGOs
/// and stores recommended NGO IDs in the donation document.
library;

import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:meal_rescue/features/donation/data/repositories/firebase_donation_repository.dart';
import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';
import 'package:meal_rescue/features/auth/presentation/providers/auth_providers.dart';
import 'package:meal_rescue/services/matching_providers.dart';
import 'package:meal_rescue/services/service_providers.dart';

// ── Donor's donations ────────────────────────────────────────────────

/// Fetches donations created by a specific donor.
final donorDonationsProvider = FutureProvider.autoDispose
    .family<List<DonationEntity>, String>((ref, donorId) async {
      final repo = ref.read(donationRepositoryProvider);
      return repo.getDonationsByDonor(donorId);
    });

// ── Open donations (for NGO browsing) ────────────────────────────────

/// Real-time stream of all donations with status `'open'`.
final openDonationsProvider = StreamProvider.autoDispose<List<DonationEntity>>((
  ref,
) {
  final repo =
      ref.read(donationRepositoryProvider) as FirebaseDonationRepository;
  return repo.watchOpenDonations().map((list) {
    return list.where((d) => d.shouldShowInDiscovery).toList();
  });
});

// ── NGO accepted donations ───────────────────────────────────────────

/// Real-time stream of donations accepted by a specific NGO.
final ngoDonationsProvider = StreamProvider.autoDispose
    .family<List<DonationEntity>, String>((ref, ngoId) {
      final repo = ref.read(donationRepositoryProvider);
      return repo.watchDonationsAcceptedByNgo(ngoId);
    });

/// Fetches all completed donations for an NGO that have been rated.
final ngoRatingHistoryProvider = FutureProvider.autoDispose
    .family<List<DonationEntity>, String>((ref, ngoId) async {
      final repo = ref.read(donationRepositoryProvider);
      final all = await repo.getDonationsAcceptedByNgo(ngoId);
      return all
          .where((d) => d.status == 'completed' && d.ratingGiven)
          .toList();
    });

// ── All donations (for dashboard stats) ──────────────────────────────

/// Real-time stream of every donation for aggregate stats / map.
final allDonationsProvider = StreamProvider.autoDispose<List<DonationEntity>>((
  ref,
) {
  final repo =
      ref.read(donationRepositoryProvider) as FirebaseDonationRepository;
  return repo.watchAllDonations();
});

/// Real-time stream of a specific donation.
final singleDonationProvider = StreamProvider.autoDispose
    .family<DonationEntity?, String>((ref, id) {
      final repo = ref.read(donationRepositoryProvider);
      return repo.watchDonation(id);
    });

// ── Action: Create donation ──────────────────────────────────────────

/// Provider that exposes a notifier for creating new donations.
final createDonationProvider =
    StateNotifierProvider<CreateDonationNotifier, AsyncValue<void>>((ref) {
      return CreateDonationNotifier(ref);
    });

/// Handles the creation of new donation posts + AI matching (Phase 5).
class CreateDonationNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref _ref;
  CreateDonationNotifier(this._ref) : super(const AsyncValue.data(null));

  /// Create a donation, upload food image if provided, run AI matching, and store.
  Future<bool> create(DonationEntity donation, {File? imageFile}) async {
    state = const AsyncValue.loading();
    try {
      final repo = _ref.read(donationRepositoryProvider);
      final user = _ref.read(currentUserProvider);
      String? imageUrl;

      print('Creating donation. User ID: ${user?.id}');

      // 1. Create doc first to get ID
      var finalDonation = donation;
      DonationEntity created;
      try {
        created = await repo.createDonation(finalDonation);
        print('Donation created in Firestore with ID: ${created.id}');
      } catch (e) {
        print('FAILED to create donation in Firestore: $e');
        rethrow;
      }

      // 2. If image exists, upload and update
      if (imageFile != null) {
        print('Uploading image for donation: ${created.id}');
        final storage = _ref.read(storageServiceProvider);
        try {
          imageUrl = await storage.uploadDonationFoodImage(
            created.id,
            imageFile,
          );
          print('Image uploaded: $imageUrl');

          await repo.updateDonationImageUrl(created.id, imageUrl);
          print('Updated donation with image URL');
          finalDonation = created.copyWith(foodImageUrl: imageUrl);
        } catch (e) {
          print('FAILED image upload/update: $e');
          // We still keep the donation, but error it so user knows?
          // Or just continue? For now, rethrow.
          rethrow;
        }
      } else {
        finalDonation = created;
      }

      // ── Phase 5: AI Matching ─────────────────────────────────
      // Run matching engine to find top NGOs for this donation
      try {
        print('Running AI matching...');
        final engine = _ref.read(matchingEngineProvider);
        final ngos = await _ref.read(allNgosProvider.future);
        final ranked = await engine.rankNgos(
          donation: finalDonation,
          candidates: ngos,
        );

        if (ranked.isNotEmpty) {
          final topIds = ranked.take(5).map((s) => s.ngo.id).toList();
          await repo.saveRecommendedNgos(created.id, topIds);
          print('AI matching complete. Saved NGOs: $topIds');
        }
      } catch (e) {
        print('AI matching failed (non-critical): $e');
      }

      // Invalidate caches so lists refresh
      _ref.invalidate(donorDonationsProvider);
      _ref.invalidate(openDonationsProvider);
      _ref.invalidate(allDonationsProvider);

      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      print('CRITICAL FAILURE in CreateDonationNotifier: $e');
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

// ── Action: Accept donation ──────────────────────────────────────────

/// Provider that exposes a notifier for accepting donations (NGO action).
final acceptDonationProvider =
    StateNotifierProvider<AcceptDonationNotifier, AsyncValue<void>>((ref) {
      return AcceptDonationNotifier(ref);
    });

class AcceptDonationNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref _ref;
  AcceptDonationNotifier(this._ref) : super(const AsyncValue.data(null));

  Future<bool> accept(String donationId, String ngoId) async {
    state = const AsyncValue.loading();
    try {
      final repo = _ref.read(donationRepositoryProvider);
      await repo.acceptDonation(donationId, ngoId);

      _ref.invalidate(openDonationsProvider);
      _ref.invalidate(ngoDonationsProvider);
      _ref.invalidate(allDonationsProvider);

      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

// ── Action: Cancel donation (Donor) ────────────────────────────────────

final cancelDonationByDonorProvider =
    StateNotifierProvider<CancelDonationByDonorNotifier, AsyncValue<void>>((
      ref,
    ) {
      return CancelDonationByDonorNotifier(ref);
    });

class CancelDonationByDonorNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref _ref;
  CancelDonationByDonorNotifier(this._ref) : super(const AsyncValue.data(null));

  Future<bool> cancel(String donationId) async {
    state = const AsyncValue.loading();
    try {
      final repo = _ref.read(donationRepositoryProvider);
      await repo.cancelDonationByDonor(donationId);

      _ref.invalidate(donorDonationsProvider);
      _ref.invalidate(openDonationsProvider);
      _ref.invalidate(allDonationsProvider);

      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

// ── Action: Cancel pickup (NGO) ──────────────────────────────────────

final cancelPickupByNgoProvider =
    StateNotifierProvider<CancelPickupByNgoNotifier, AsyncValue<void>>((ref) {
      return CancelPickupByNgoNotifier(ref);
    });

class CancelPickupByNgoNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref _ref;
  CancelPickupByNgoNotifier(this._ref) : super(const AsyncValue.data(null));

  Future<bool> cancelPickup(String donationId) async {
    state = const AsyncValue.loading();
    try {
      final repo = _ref.read(donationRepositoryProvider);
      await repo.cancelPickupByNgo(donationId);

      _ref.invalidate(ngoDonationsProvider);
      _ref.invalidate(openDonationsProvider);
      _ref.invalidate(allDonationsProvider);

      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

// ── Action: Delete donation (Donor) ────────────────────────────────────

final deleteDonationProvider =
    StateNotifierProvider<DeleteDonationNotifier, AsyncValue<void>>((ref) {
      return DeleteDonationNotifier(ref);
    });

class DeleteDonationNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref _ref;
  DeleteDonationNotifier(this._ref) : super(const AsyncValue.data(null));

  Future<bool> deleteDonation(String donationId) async {
    state = const AsyncValue.loading();
    try {
      final repo = _ref.read(donationRepositoryProvider);
      await repo.deleteDonation(donationId);

      _ref.invalidate(donorDonationsProvider);
      _ref.invalidate(openDonationsProvider);
      _ref.invalidate(allDonationsProvider);

      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

// ── Action: Mark as Delivered ────────────────────────────────────────

final markAsDeliveredProvider =
    StateNotifierProvider<MarkAsDeliveredNotifier, AsyncValue<void>>((ref) {
      return MarkAsDeliveredNotifier(ref);
    });

class MarkAsDeliveredNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref _ref;
  MarkAsDeliveredNotifier(this._ref) : super(const AsyncValue.data(null));

  Future<bool> mark(String donationId) async {
    state = const AsyncValue.loading();
    try {
      final repo = _ref.read(donationRepositoryProvider);
      await repo.markAsDelivered(donationId);

      _ref.invalidate(donorDonationsProvider);
      _ref.invalidate(ngoDonationsProvider);
      _ref.invalidate(allDonationsProvider);

      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

// ── Action: Confirm Receipt ──────────────────────────────────────────

final confirmReceiptProvider =
    StateNotifierProvider<ConfirmReceiptNotifier, AsyncValue<void>>((ref) {
      return ConfirmReceiptNotifier(ref);
    });

class ConfirmReceiptNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref _ref;
  ConfirmReceiptNotifier(this._ref) : super(const AsyncValue.data(null));

  Future<bool> confirm(String donationId) async {
    state = const AsyncValue.loading();
    try {
      final repo = _ref.read(donationRepositoryProvider);
      await repo.confirmReceipt(donationId);

      _ref.invalidate(donorDonationsProvider);
      _ref.invalidate(ngoDonationsProvider);
      _ref.invalidate(allDonationsProvider);

      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

// ── Action: Complete donation ────────────────────────────────────────

/// Provider for marking a donation as completed.
final completeDonationProvider =
    StateNotifierProvider<CompleteDonationNotifier, AsyncValue<void>>((ref) {
      return CompleteDonationNotifier(ref);
    });

class CompleteDonationNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref _ref;
  CompleteDonationNotifier(this._ref) : super(const AsyncValue.data(null));

  /// Complete a donation with optional proof images.
  Future<bool> complete(
    String donationId, [
    List<File> proofImages = const [],
  ]) async {
    state = const AsyncValue.loading();
    try {
      final storage = _ref.read(storageServiceProvider);
      final repo = _ref.read(donationRepositoryProvider);

      // 1. Upload all proof images
      final List<String> proofUrls = [];
      for (final image in proofImages) {
        final url = await storage.uploadDonationProofImage(donationId, image);
        proofUrls.add(url);
      }

      // 2. Update status and proof URLs in Firestore
      await repo.completeDonationWithProof(donationId, proofUrls);

      _ref.invalidate(donorDonationsProvider);
      _ref.invalidate(ngoDonationsProvider);
      _ref.invalidate(allDonationsProvider);

      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      debugPrint('Proof Submission Error: $e');
      debugPrint('Stacktrace: $st');
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

// ── Action: Rate NGO ──────────────────────────────────────────────────

/// Provider for submitting ratings.
final submitRatingProvider =
    StateNotifierProvider<SubmitRatingNotifier, AsyncValue<void>>((ref) {
      return SubmitRatingNotifier(ref);
    });

class SubmitRatingNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref _ref;
  SubmitRatingNotifier(this._ref) : super(const AsyncValue.data(null));

  /// Submit a rating for a completed donation and update NGO aggregates.
  Future<bool> submit({
    required String donationId,
    required String ngoId,
    required int rating,
  }) async {
    state = const AsyncValue.loading();
    try {
      final repo = _ref.read(donationRepositoryProvider);

      // 1. Save rating to donation doc
      await repo.submitRating(donationId, rating);

      // 2. Update NGO aggregate stats (transactional)
      await repo.updateNgoRating(ngoId, rating);

      // 3. Refresh lists
      _ref.invalidate(donorDonationsProvider);

      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

// ── Action: Expire donation ──────────────────────────────────────────

/// Provider for expiring donations when the countdown reaches zero.
final expireDonationProvider =
    StateNotifierProvider<ExpireDonationNotifier, AsyncValue<void>>((ref) {
      return ExpireDonationNotifier(ref);
    });

class ExpireDonationNotifier extends StateNotifier<AsyncValue<void>> {
  final Ref _ref;
  ExpireDonationNotifier(this._ref) : super(const AsyncValue.data(null));

  /// Trigger the backend to expire the donation and record metrics.
  Future<bool> expire(String donationId) async {
    state = const AsyncValue.loading();
    try {
      final repo = _ref.read(donationRepositoryProvider);

      await repo.expireDonation(donationId);

      _ref.invalidate(donorDonationsProvider);
      _ref.invalidate(openDonationsProvider);
      _ref.invalidate(allDonationsProvider);
      _ref.invalidate(singleDonationProvider(donationId));

      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

// ── Expiry Countdown Timer ──────────────────────────────────────────

/// Yields the remaining duration every second until expiry.
final expiryCountdownProvider = StreamProvider.autoDispose
    .family<Duration, DateTime>((ref, expiresAt) async* {
      while (true) {
        final now = DateTime.now();
        final remaining = expiresAt.difference(now);

        if (remaining.isNegative) {
          yield Duration.zero;
          break;
        }

        yield remaining;
        await Future.delayed(const Duration(seconds: 1));
      }
    });
