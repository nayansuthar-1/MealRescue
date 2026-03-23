/// **Domain Layer – Donation Repository Contract**
///
/// Defines all operations the app needs for managing donations.
/// Concrete implementations live in the data layer.
library;

import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';

/// Contract for donation-related operations.
abstract class DonationRepository {
  /// Create a new donation post.
  Future<DonationEntity> createDonation(DonationEntity donation);

  /// Fetch all donations created by a specific donor.
  Future<List<DonationEntity>> getDonationsByDonor(String donorId);

  /// Fetch all open donations (available for NGOs to accept).
  Future<List<DonationEntity>> getOpenDonations();

  /// Accept a donation on behalf of an NGO.
  ///
  /// Sets [status] to `'accepted'` and records the [ngoId].
  Future<DonationEntity> acceptDonation(String donationId, String ngoId);

  /// Cancel an accepted pickup by the NGO, reverting it to open status.
  Future<void> cancelPickupByNgo(String donationId);

  /// Cancel the donation entirely by the Donor, marking it as cancelled.
  Future<void> cancelDonationByDonor(String donationId);

  /// Permanently delete a donation from the repository.
  Future<void> deleteDonation(String donationId);

  /// Mark a donation as delivered by the donor.
  Future<DonationEntity> markAsDelivered(String donationId);

  /// Confirm receipt of a donation by the NGO.
  Future<DonationEntity> confirmReceipt(String donationId);

  /// Mark a donation as completed (picked up / delivered).
  Future<DonationEntity> completeDonation(String donationId);

  /// Fetch all donations accepted by a specific NGO.
  Future<List<DonationEntity>> getDonationsAcceptedByNgo(String ngoId);

  /// Real-time stream of donations accepted by a specific NGO.
  Stream<List<DonationEntity>> watchDonationsAcceptedByNgo(String ngoId);

  /// Real-time stream of a specific donation.
  Stream<DonationEntity?> watchDonation(String donationId);

  /// Fetch all donations regardless of status (for dashboard stats).
  Future<List<DonationEntity>> getAllDonations();

  /// Complete a donation with optional proof image URLs.
  Future<DonationEntity> completeDonationWithProof(
    String donationId,
    List<String> proofImageUrls,
  );

  /// Submit a rating (1–5) for a completed donation. Sets ratingGiven=true.
  Future<void> submitRating(String donationId, int rating);

  /// Atomically update the NGO's aggregate rating in the users collection.
  Future<void> updateNgoRating(String ngoId, int newRating);

  /// Update the food image URL for an existing donation.
  Future<void> updateDonationImageUrl(String donationId, String imageUrl);

  /// Save top recommended NGO IDs for a donation (Phase 5).
  Future<void> saveRecommendedNgos(String donationId, List<String> ngoIds);

  /// Mark a donation as expired. Penalties apply if NGO accepted it.
  Future<void> expireDonation(String donationId);
}
