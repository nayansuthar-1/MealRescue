/// **Data Layer – Firebase Donation Repository (Phase 5)**
///
/// Real implementation of [DonationRepository] using Cloud Firestore.
///
/// Each donation is a document in the `donations` collection.
/// Firestore queries replace the in-memory filtering from the mock version.
///
/// Phase 5: Added foodCategory, expiresAt, urgencyLevel, recommendedNgoIds
/// to Firestore mapping.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';
import 'package:meal_rescue/features/donation/domain/repositories/donation_repository.dart';
import 'package:meal_rescue/services/notification_service.dart';

class FirebaseDonationRepository implements DonationRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Reference to the "donations" collection in Firestore.
  CollectionReference<Map<String, dynamic>> get _donations =>
      _firestore.collection('donations');

  // ── DonationRepository implementation ──────────────────────────────

  Future<void> _createAndPushNotification({
    required String targetUserId,
    required String title,
    required String body,
    required String type,
    required String relatedId,
  }) async {
    await _firestore.collection('notifications').add({
      'userId': targetUserId,
      'title': title,
      'body': body,
      'type': type,
      'relatedId': relatedId,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // Trigger push!
    await NotificationService().sendPushNotification(
      targetUserId: targetUserId,
      title: title,
      body: body,
      type: type,
      relatedId: relatedId,
    );
  }

  @override
  Future<DonationEntity> createDonation(DonationEntity donation) async {
    try {
      // Let Firestore generate the document ID
      final docRef = await _donations.add(_toMap(donation));
      final donationId = docRef.id;

      // ── Notify Nearby NGOs (10km Radius) ──
      if (donation.latitude != null && donation.longitude != null) {
        _notifyNearbyNgos(
          donationId,
          donation.foodType,
          donation.latitude!,
          donation.longitude!,
          donation.donorId,
        );
      }

      // Return the entity with the Firestore-generated ID
      return donation.copyWith(id: donationId);
    } catch (e) {
      throw Exception('Failed to create donation: $e');
    }
  }

  Future<void> _notifyNearbyNgos(
    String donationId,
    String foodType,
    double lat,
    double lng,
    String excludeUserId,
  ) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .where('role', isEqualTo: 'ngo')
          .get();

      final batch = _firestore.batch();
      int count = 0;

      for (var doc in snapshot.docs) {
        if (doc.id == excludeUserId) continue; // Skip the donor who created it

        final data = doc.data();

        // Extra safeguard: explicitly skip if this user is somehow still the donor
        if (data['id'] == excludeUserId) continue;

        final nLat = data['latitude'] as double?;
        final nLng = data['longitude'] as double?;

        if (nLat != null && nLng != null) {
          final distance = Geolocator.distanceBetween(lat, lng, nLat, nLng);
          if (distance <= 15000) {
            // 15km radius
            final notifRef = _firestore.collection('notifications').doc();
            batch.set(notifRef, {
              'userId': doc.id,
              'title': 'New Donation Nearby',
              'body':
                  'A new donation "$foodType" is available within 15km of your location.',
              'type': 'donation_nearby',
              'relatedId': donationId,
              'isRead': false,
              'createdAt': FieldValue.serverTimestamp(),
            });
            count++;

            NotificationService().sendPushNotification(
              targetUserId: doc.id,
              title: 'New Donation Nearby',
              body:
                  'A new donation "$foodType" is available within 15km of your location.',
              type: 'donation_nearby',
              relatedId: donationId,
            );
          }
        }
      }

      if (count > 0) await batch.commit();
    } catch (e) {
      print('Error notifying nearby NGOs: $e');
    }
  }

  @override
  Future<List<DonationEntity>> getDonationsByDonor(String donorId) async {
    try {
      final snapshot = await _donations
          .where('donorId', isEqualTo: donorId)
          .get();

      final list = snapshot.docs.map(_fromDoc).toList();
      list.sort((a, b) => b.pickupTime.compareTo(a.pickupTime));
      return list;
    } catch (e) {
      throw Exception('Failed to fetch donor donations: $e');
    }
  }

  @override
  Future<List<DonationEntity>> getOpenDonations() async {
    try {
      final snapshot = await _donations
          .where('status', isEqualTo: 'open')
          .get();

      final list = snapshot.docs.map(_fromDoc).toList();
      list.sort((a, b) => b.pickupTime.compareTo(a.pickupTime));
      return list;
    } catch (e) {
      throw Exception('Failed to fetch open donations: $e');
    }
  }

  /// Real-time stream of open donations.
  Stream<List<DonationEntity>> watchOpenDonations() {
    return _donations.where('status', isEqualTo: 'open').snapshots().map((
      snap,
    ) {
      final list = snap.docs.map(_fromDoc).toList();
      list.sort((a, b) => b.pickupTime.compareTo(a.pickupTime));
      return list;
    });
  }

  /// Real-time stream of all donations.
  Stream<List<DonationEntity>> watchAllDonations() {
    return _donations.snapshots().map((snap) {
      final list = snap.docs.map(_fromDoc).toList();
      list.sort((a, b) => b.pickupTime.compareTo(a.pickupTime));
      return list;
    });
  }

  @override
  Future<DonationEntity> acceptDonation(String donationId, String ngoId) async {
    try {
      final docRef = _donations.doc(donationId);

      // Check if expired before accepting
      final snap = await docRef.get();
      final donation = _fromDoc(snap);
      if (donation.isExpired) {
        throw Exception('This donation has expired and cannot be accepted.');
      }

      await docRef.update({'status': 'accepted', 'ngoId': ngoId});

      // Increment totalAccepted on the NGO user doc
      await _firestore.collection('users').doc(ngoId).update({
        'totalAccepted': FieldValue.increment(1),
        'acceptedTodayCount': FieldValue.increment(1),
      });

      // Notify Donor
      final updatedSnap = await docRef.get();
      final data = updatedSnap.data();
      final donorId = data?['donorId'] as String?;
      if (donorId != null) {
        final ngoSnap = await _firestore.collection('users').doc(ngoId).get();
        final ngoName = ngoSnap.data()?['name'] as String? ?? 'An NGO';

        await _createAndPushNotification(
          targetUserId: donorId,
          title: 'Donation Accepted! 🤝',
          body:
              '"$ngoName" has accepted your donation "${data?['foodType']}". They will contact you shortly.',
          type: 'donation_accepted',
          relatedId: donationId,
        );

        // Notify NGO
        await _createAndPushNotification(
          targetUserId: ngoId,
          title: 'Donation Accepted! 🤝',
          body:
              'You have accepted a donation "${data?['foodType']}". Please arrange for pickup.',
          type: 'donation_accepted',
          relatedId: donationId,
        );
      }

      // Return the updated entity
      return _fromDoc(updatedSnap);
    } catch (e) {
      throw Exception('Failed to accept donation: $e');
    }
  }

  @override
  Future<void> cancelPickupByNgo(String donationId) async {
    try {
      print('DEBUG: NGO cancelling pickup for donation: $donationId');
      final docRef = _donations.doc(donationId);
      // Read current donation to get the ngoId before clearing it
      final docSnap = await docRef.get();
      final ngoId = docSnap.data()?['ngoId'] as String?;

      await docRef.update({'status': 'open', 'ngoId': FieldValue.delete()});
      print('DEBUG: Donation status updated to open');

      // Decrement the NGO's counters
      if (ngoId != null && ngoId.isNotEmpty) {
        await _firestore.collection('users').doc(ngoId).update({
          'totalAccepted': FieldValue.increment(-1),
          'acceptedTodayCount': FieldValue.increment(-1),
        });

        // Notify Donor
        final donorId = docSnap.data()?['donorId'] as String?;
        if (donorId != null) {
          final ngoSnap = await _firestore.collection('users').doc(ngoId).get();
          final ngoName = ngoSnap.data()?['name'] as String? ?? 'The NGO';

          try {
            await _createAndPushNotification(
              targetUserId: donorId,
              title: 'Pickup Cancelled ⚠️',
              body:
                  '"$ngoName" is no longer able to pick up your donation "${docSnap.data()?['foodType']}". It is now open again.',
              type: 'donation_cancelled',
              relatedId: donationId,
            );

            await _createAndPushNotification(
              targetUserId: ngoId,
              title: 'Pickup Cancelled ⚠️',
              body:
                  'You have cancelled the pickup for donation "${docSnap.data()?['foodType']}".',
              type: 'donation_cancelled',
              relatedId: donationId,
            );
          } catch (e) {
            print(
              'DEBUG: Error sending notifications for pickup cancellation: $e',
            );
          }
        }
      }
    } catch (e) {
      print('DEBUG: FAILED to cancel pickup by NGO: $e');
      throw Exception('Failed to cancel pickup by NGO: $e');
    }
  }

  @override
  Future<void> cancelDonationByDonor(String donationId) async {
    try {
      print('DEBUG: Donor cancelling/releasing donation: $donationId');
      final docRef = _donations.doc(donationId);
      final docSnap = await docRef.get();
      final ngoId = docSnap.data()?['ngoId'] as String?;

      await docRef.update({'status': 'open', 'ngoId': FieldValue.delete()});
      print('DEBUG: Donation status updated back to open');

      final donorId = docSnap.data()?['donorId'] as String?;
      final foodType = docSnap.data()?['foodType'] as String? ?? 'Donation';

      // Always notify Donor for confirmation
      if (donorId != null) {
        try {
          await _createAndPushNotification(
            targetUserId: donorId,
            title: 'Pickup Cancelled',
            body:
                'You have cancelled the pickup for "$foodType". It is now open for other NGOs.',
            type: 'donation_cancelled',
            relatedId: donationId,
          );
        } catch (e) {
          print('DEBUG: Error notifying Donor of cancellation: $e');
        }
      }

      // Decrement the NGO's counters if they had already accepted it
      if (ngoId != null && ngoId.isNotEmpty) {
        await _firestore.collection('users').doc(ngoId).update({
          'totalAccepted': FieldValue.increment(-1),
          'acceptedTodayCount': FieldValue.increment(-1),
        });

        // Notify NGO that donor cancelled it
        try {
          await _createAndPushNotification(
            targetUserId: ngoId,
            title: 'Pickup Cancelled by Donor 🚫',
            body:
                'The donor has cancelled your pickup for "$foodType". It is now open for others.',
            type: 'donation_cancelled',
            relatedId: donationId,
          );
        } catch (e) {
          print('DEBUG: Error notifying NGO of donor cancellation: $e');
        }
      }
      print('DEBUG: Donation release flow complete');
    } catch (e) {
      print('DEBUG: FAILED to release donation by Donor: $e');
      throw Exception('Failed to cancel donation by Donor: $e');
    }
  }

  @override
  Future<void> deleteDonation(String donationId) async {
    try {
      await _donations.doc(donationId).delete();
    } catch (e) {
      throw Exception('Failed to delete donation: $e');
    }
  }

  @override
  Future<DonationEntity> markAsDelivered(String donationId) async {
    try {
      final docRef = _donations.doc(donationId);
      await docRef.update({
        'status': 'delivered',
        'deliveredAt': FieldValue.serverTimestamp(),
      });

      // Notify Donor & NGO
      final docSnap = await docRef.get();
      final data = docSnap.data();
      final donorId = data?['donorId'] as String?;
      final ngoId = data?['ngoId'] as String?;

      if (donorId != null) {
        await _createAndPushNotification(
          targetUserId: donorId,
          title: 'Out for Delivery! 🚚',
          body:
              'Your donation "${data?['foodType']}" is now being delivered to the recipients.',
          type: 'donation_delivered',
          relatedId: donationId,
        );
      }

      if (ngoId != null && ngoId.isNotEmpty) {
        await _createAndPushNotification(
          targetUserId: ngoId,
          title: 'Out for Delivery! 🚚',
          body:
              'You marked donation "${data?['foodType']}" as out for delivery.',
          type: 'donation_delivered',
          relatedId: donationId,
        );
      }

      return _fromDoc(docSnap);
    } catch (e) {
      throw Exception('Failed to mark as delivered: $e');
    }
  }

  @override
  Future<DonationEntity> confirmReceipt(String donationId) async {
    try {
      final docRef = _donations.doc(donationId);
      await docRef.update({'status': 'received'});

      final docSnap = await docRef.get();
      final data = docSnap.data();
      final donorId = data?['donorId'] as String?;
      final ngoId = data?['ngoId'] as String?;

      // Notify Donor
      if (donorId != null) {
        await _createAndPushNotification(
          targetUserId: donorId,
          title: 'Delivery Confirmed',
          body:
              'The NGO has confirmed receipt of your donation "${data?['foodType']}".',
          type: 'handover_confirmation',
          relatedId: donationId,
        );
      }

      // Notify NGO
      if (ngoId != null && ngoId.isNotEmpty) {
        await _createAndPushNotification(
          targetUserId: ngoId,
          title: 'Delivery Confirmed',
          body:
              'You have confirmed receipt of donation "${data?['foodType']}".',
          type: 'handover_confirmation',
          relatedId: donationId,
        );
      }

      return _fromDoc(docSnap);
    } catch (e) {
      throw Exception('Failed to confirm receipt: $e');
    }
  }

  @override
  Future<DonationEntity> completeDonation(String donationId) async {
    try {
      final docRef = _donations.doc(donationId);

      await docRef.update({
        'status': 'completed',
        'completedAt': FieldValue.serverTimestamp(),
      });

      final updated = await docRef.get();
      final data = updated.data();
      final donorId = data?['donorId'] as String?;
      final ngoId = data?['ngoId'] as String?;

      // Notify Donor
      if (donorId != null) {
        await _createAndPushNotification(
          targetUserId: donorId,
          title: 'Donation Completed! 🎉',
          body:
              'Your donation "${data?['foodType']}" has been successfully completed. Thank you for your kindness!',
          type: 'donation_completed',
          relatedId: donationId,
        );
      }

      // Notify NGO
      if (ngoId != null && ngoId.isNotEmpty) {
        await _createAndPushNotification(
          targetUserId: ngoId,
          title: 'Donation Completed! 🎉',
          body:
              'Donation "${data?['foodType']}" has been successfully completed.',
          type: 'donation_completed',
          relatedId: donationId,
        );
      }

      return _fromDoc(updated);
    } catch (e) {
      throw Exception('Failed to complete donation: $e');
    }
  }

  @override
  Future<List<DonationEntity>> getDonationsAcceptedByNgo(String ngoId) async {
    try {
      final snapshot = await _donations.where('ngoId', isEqualTo: ngoId).get();

      final list = snapshot.docs.map(_fromDoc).toList();
      list.sort((a, b) => b.pickupTime.compareTo(a.pickupTime));
      return list;
    } catch (e) {
      throw Exception('Failed to fetch NGO donations: $e');
    }
  }

  /// Real-time stream of donations accepted by a specific NGO.
  @override
  Stream<List<DonationEntity>> watchDonationsAcceptedByNgo(String ngoId) {
    return _donations.where('ngoId', isEqualTo: ngoId).snapshots().map((snap) {
      final list = snap.docs.map(_fromDoc).toList();
      list.sort((a, b) => b.pickupTime.compareTo(a.pickupTime));
      return list;
    });
  }

  @override
  Stream<DonationEntity?> watchDonation(String donationId) {
    return _donations.doc(donationId).snapshots().map((snap) {
      if (!snap.exists) return null;
      return _fromDoc(snap);
    });
  }

  @override
  Future<List<DonationEntity>> getAllDonations() async {
    try {
      final snapshot = await _donations.get();

      final list = snapshot.docs.map(_fromDoc).toList();
      list.sort((a, b) => b.pickupTime.compareTo(a.pickupTime));
      return list;
    } catch (e) {
      throw Exception('Failed to fetch all donations: $e');
    }
  }

  /// Save the recommended NGO IDs to a donation document (Phase 5).
  @override
  Future<void> saveRecommendedNgos(
    String donationId,
    List<String> ngoIds,
  ) async {
    try {
      await _donations.doc(donationId).update({'recommendedNgoIds': ngoIds});
    } catch (e) {
      throw Exception('Failed to save recommended NGOs: $e');
    }
  }

  @override
  Future<void> updateDonationImageUrl(
    String donationId,
    String imageUrl,
  ) async {
    try {
      await _donations.doc(donationId).update({'foodImageUrl': imageUrl});
    } catch (e) {
      throw Exception('Failed to update donation image URL: $e');
    }
  }

  // ── JSON ↔ Entity Conversion ───────────────────────────────────────

  /// Convert a [DonationEntity] to a Firestore-compatible map.
  Map<String, dynamic> _toMap(DonationEntity donation) {
    return {
      'donorId': donation.donorId,
      'foodType': donation.foodType,
      'foodCategory': donation.foodCategory,
      'quantity': donation.quantity,
      'pickupTime': Timestamp.fromDate(donation.pickupTime),
      'expiresAt': donation.expiresAt != null
          ? Timestamp.fromDate(donation.expiresAt!)
          : null,
      'urgencyLevel': donation.urgencyLevel,
      'location': donation.location,
      'latitude': donation.latitude,
      'longitude': donation.longitude,
      'status': donation.status,
      'ngoId': donation.acceptedBy,
      'recommendedNgoIds': donation.recommendedNgoIds,
      'completedAt': donation.completedAt != null
          ? Timestamp.fromDate(donation.completedAt!)
          : null,
      'foodImageUrl': donation.foodImageUrl,
      'proofImageUrls': donation.proofImageUrls,
      'ratingGiven': donation.ratingGiven,
      'rating': donation.rating,
      'rejectionReason': donation.rejectionReason,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  /// Convert a Firestore document snapshot to a [DonationEntity].
  DonationEntity _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return DonationEntity(
      id: doc.id,
      donorId: data['donorId'] as String? ?? '',
      foodType: data['foodType'] as String? ?? '',
      foodCategory: data['foodCategory'] as String? ?? 'cooked',
      quantity: data['quantity'] as String? ?? '',
      pickupTime:
          (data['pickupTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      expiresAt: (data['expiresAt'] as Timestamp?)?.toDate(),
      urgencyLevel: data['urgencyLevel'] as String? ?? 'medium',
      location: data['location'] as String? ?? '',
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      status: data['status'] as String? ?? 'open',
      acceptedBy: data['ngoId'] as String?,
      recommendedNgoIds:
          (data['recommendedNgoIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      completedAt: (data['completedAt'] as Timestamp?)?.toDate(),
      foodImageUrl: data['foodImageUrl'] as String?,
      proofImageUrls:
          (data['proofImageUrls'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      ratingGiven: data['ratingGiven'] as bool? ?? false,
      rating: data['rating'] as int?,
      rejectionReason: data['rejectionReason'] as String?,
    );
  }

  @override
  Future<DonationEntity> completeDonationWithProof(
    String donationId,
    List<String> proofImageUrls,
  ) async {
    try {
      final docRef = _donations.doc(donationId);
      final updates = <String, dynamic>{
        'status': 'pending_approval',
        'completedAt': FieldValue.serverTimestamp(),
      };
      if (proofImageUrls.isNotEmpty) {
        updates['proofImageUrls'] = proofImageUrls;
      }

      await docRef.update(updates);

      // ── Create Admin Notification ──
      try {
        await _firestore.collection('notifications').add({
          'title': 'New Donation Proof Uploaded',
          'body':
              'A distribution proof for "$donationId" is awaiting your approval.',
          'type': 'donation_approval',
          'relatedId': donationId,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        // Log error but don't fail the donation completion
        print('Error creating admin notification: $e');
      }

      final updated = await docRef.get();
      final data = updated.data();
      final donorId = data?['donorId'] as String?;
      final ngoId = data?['ngoId'] as String?;

      // Notify Donor
      if (donorId != null) {
        await _createAndPushNotification(
          targetUserId: donorId,
          title: 'Proof Submitted! 📸',
          body:
              'The NGO has submitted proof of distribution for your donation "${data?['foodType']}". It is pending admin approval.',
          type: 'donation_proof_submitted',
          relatedId: donationId,
        );
      }

      // Notify NGO
      if (ngoId != null && ngoId.isNotEmpty) {
        await _createAndPushNotification(
          targetUserId: ngoId,
          title: 'Proof Submitted! 📸',
          body:
              'Your proof of distribution for "${data?['foodType']}" was successfully submitted and is under review.',
          type: 'donation_proof_submitted',
          relatedId: donationId,
        );
      }

      return _fromDoc(updated);
    } catch (e) {
      throw Exception('Failed to complete donation with proof: $e');
    }
  }

  @override
  Future<void> submitRating(String donationId, int rating) async {
    try {
      await _donations.doc(donationId).update({
        'rating': rating,
        'ratingGiven': true,
      });
    } catch (e) {
      throw Exception('Failed to submit rating: $e');
    }
  }

  @override
  Future<void> updateNgoRating(String ngoId, int newRating) async {
    try {
      final ngoRef = _firestore.collection('users').doc(ngoId);

      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(ngoRef);
        if (!snapshot.exists) return;

        final data = snapshot.data()!;
        final int currentRatingSum = (data['ratingSum'] as num?)?.toInt() ?? 0;
        final int currentTotalRatings =
            (data['totalRatings'] as num?)?.toInt() ?? 0;

        final newSum = currentRatingSum + newRating;
        final newTotal = currentTotalRatings + 1;
        final newAvg = newSum / newTotal;

        transaction.update(ngoRef, {
          'ratingSum': newSum,
          'totalRatings': newTotal,
          'averageRating': newAvg,
        });
      });
    } catch (e) {
      throw Exception('Failed to update NGO ratings: $e');
    }
  }

  @override
  Future<void> expireDonation(String donationId) async {
    try {
      final docRef = _donations.doc(donationId);
      final docSnap = await docRef.get();
      if (!docSnap.exists) return;

      final data = docSnap.data()!;
      if (data['status'] == 'completed' || data['status'] == 'expired') return;

      await docRef.update({'status': 'expired'});

      final donorId = data['donorId'] as String?;
      final ngoId = data['acceptedBy'] as String?;
      final foodType = data['foodType'] as String? ?? 'Food';

      // Notify donor
      if (donorId != null) {
        await _createAndPushNotification(
          targetUserId: donorId,
          title: 'Donation Expired',
          body:
              'Your donation "$foodType" has expired and is no longer available.',
          type: 'donation_expired',
          relatedId: donationId,
        );
      }

      // Notify NGO and apply penalty if accepted but not completed
      if (ngoId != null && data['status'] == 'accepted') {
        await _createAndPushNotification(
          targetUserId: ngoId,
          title: 'Pickup Expired',
          body:
              'The donation "$foodType" has expired before pickup was completed.',
          type: 'pickup_expired',
          relatedId: donationId,
        );

        // Apply penalty
        final ngoRef = _firestore.collection('users').doc(ngoId);
        final ngoSnap = await ngoRef.get();
        if (ngoSnap.exists) {
          final ngoData = ngoSnap.data()!;
          final currentScore =
              (ngoData['reliabilityScore'] as num?)?.toDouble() ?? 0.5;
          final newScore = (currentScore - 0.1).clamp(0.0, 1.0);
          await ngoRef.update({'reliabilityScore': newScore});
        }

        // Record metric
        await _firestore.collection('ngo_metrics').add({
          'ngoId': ngoId,
          'donationId': donationId,
          'penaltyAmount': 0.1,
          'reason': 'expired_pickup',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      print('Error expiring donation: $e');
      throw Exception('Failed to expire donation: $e');
    }
  }
}
