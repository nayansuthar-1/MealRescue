/// **Data Layer – Mock Donation Repository**
///
/// In-memory implementation that simulates a backend database.
/// Pre-loaded with sample donations so the app feels alive on first launch.
library;

import 'dart:async';
import 'package:uuid/uuid.dart';

import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';
import 'package:meal_rescue/features/donation/domain/repositories/donation_repository.dart';

class MockDonationRepository implements DonationRepository {
  final _uuid = const Uuid();

  // ── In-memory donation store ────────────────────────────────────────
  final List<DonationEntity> _donations = [
    // Pre-seeded demo data for the donor "donor-001"
    DonationEntity(
      id: 'don-001',
      donorId: 'donor-001',
      foodType: 'Cooked Meals',
      quantity: 'Serves 30 people',
      pickupTime: DateTime.now().add(const Duration(hours: 2)),
      location: 'MG Road, Bangalore',
      status: 'open',
    ),
    DonationEntity(
      id: 'don-002',
      donorId: 'donor-001',
      foodType: 'Packaged Snacks',
      quantity: '50 packets',
      pickupTime: DateTime.now().add(const Duration(hours: 4)),
      location: 'Koramangala, Bangalore',
      status: 'open',
    ),
    DonationEntity(
      id: 'don-003',
      donorId: 'donor-001',
      foodType: 'Fresh Fruits',
      quantity: '10 kg',
      pickupTime: DateTime.now().add(const Duration(hours: 1)),
      location: 'Indiranagar, Bangalore',
      status: 'accepted',
      acceptedBy: 'ngo-001',
    ),
    DonationEntity(
      id: 'don-004',
      donorId: 'donor-001',
      foodType: 'Rice & Dal',
      quantity: 'Serves 50 people',
      pickupTime: DateTime.now().subtract(const Duration(hours: 3)),
      location: 'HSR Layout, Bangalore',
      status: 'completed',
      acceptedBy: 'ngo-001',
    ),
  ];

  // ── DonationRepository implementation ──────────────────────────────

  @override
  Future<DonationEntity> createDonation(DonationEntity donation) async {
    await Future.delayed(const Duration(milliseconds: 500));

    // Assign a unique ID to the new donation
    final newDonation = donation.copyWith(id: _uuid.v4());
    _donations.add(newDonation);
    return newDonation;
  }

  @override
  Future<List<DonationEntity>> getDonationsByDonor(String donorId) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return _donations.where((d) => d.donorId == donorId).toList();
  }

  @override
  Future<List<DonationEntity>> getOpenDonations() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return _donations.where((d) => d.status == 'open').toList();
  }

  @override
  Future<DonationEntity> acceptDonation(String donationId, String ngoId) async {
    await Future.delayed(const Duration(milliseconds: 500));

    final index = _donations.indexWhere((d) => d.id == donationId);
    if (index == -1) throw Exception('Donation not found');

    final updated = _donations[index].copyWith(
      status: 'accepted',
      acceptedBy: ngoId,
    );
    _donations[index] = updated;
    return updated;
  }

  @override
  Future<DonationEntity> completeDonation(String donationId) async {
    await Future.delayed(const Duration(milliseconds: 500));

    final index = _donations.indexWhere((d) => d.id == donationId);
    if (index == -1) throw Exception('Donation not found');

    final updated = _donations[index].copyWith(status: 'completed');
    _donations[index] = updated;
    return updated;
  }

  @override
  Future<List<DonationEntity>> getDonationsAcceptedByNgo(String ngoId) async {
    await Future.delayed(const Duration(milliseconds: 300));
    return _donations.where((d) => d.acceptedBy == ngoId).toList();
  }

  @override
  Stream<List<DonationEntity>> watchDonationsAcceptedByNgo(String ngoId) {
    return Stream.value(
      _donations.where((d) => d.acceptedBy == ngoId).toList(),
    );
  }

  @override
  Future<List<DonationEntity>> getAllDonations() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return List.unmodifiable(_donations);
  }

  @override
  Future<DonationEntity> completeDonationWithProof(
    String donationId,
    List<String> proofImageUrls,
  ) async {
    return completeDonation(donationId);
  }

  @override
  Future<void> cancelPickupByNgo(String donationId) async {}

  @override
  Future<void> cancelDonationByDonor(String donationId) async {}

  @override
  Future<void> deleteDonation(String donationId) async {}

  @override
  Future<DonationEntity> markAsDelivered(String donationId) async {
    return completeDonation(donationId);
  }

  @override
  Future<DonationEntity> confirmReceipt(String donationId) async {
    return completeDonation(donationId);
  }

  @override
  Stream<DonationEntity?> watchDonation(String donationId) =>
      const Stream.empty();

  @override
  Future<void> submitRating(String donationId, int rating) async {}

  @override
  Future<void> updateNgoRating(String ngoId, int newRating) async {}

  @override
  Future<void> updateDonationImageUrl(
    String donationId,
    String imageUrl,
  ) async {}

  @override
  Future<void> saveRecommendedNgos(
    String donationId,
    List<String> ngoIds,
  ) async {}

  @override
  Future<void> expireDonation(String donationId) async {}
}
