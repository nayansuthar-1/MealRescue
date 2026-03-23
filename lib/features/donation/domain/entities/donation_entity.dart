/// **Domain Layer – Donation Entity (Phase 5)**
///
/// Represents a single food donation posting.
/// Contains all business-relevant fields with no framework dependency.
///
/// Phase 3: Added [latitude] and [longitude] for GPS-based location.
/// Phase 5: Added [foodCategory], [expiresAt], [urgencyLevel],
///          [recommendedNgoIds] for AI matching.
library;

class DonationEntity {
  /// Unique identifier for this donation.
  final String id;

  /// The user ID of the donor who created this posting.
  final String donorId;

  /// Type of food being donated (e.g., "Cooked Meals", "Packaged Food").
  final String foodType;

  /// Food category for AI matching: 'veg', 'non-veg', 'packaged', 'cooked'.
  final String foodCategory;

  /// Human-readable quantity (e.g., "Serves 20", "5 kg rice").
  final String quantity;

  /// When the food can be picked up.
  final DateTime pickupTime;

  /// When the food expires (for urgency calculation).
  final DateTime? expiresAt;

  /// Urgency level: 'low', 'medium', 'high'.
  final String urgencyLevel;

  /// Human-readable address (e.g., "MG Road, Bangalore").
  final String location;

  /// GPS latitude of pickup location (null if not available).
  final double? latitude;

  /// GPS longitude of pickup location (null if not available).
  final double? longitude;

  /// Current status: `'open'`, `'accepted'`, or `'completed'`.
  final String status;

  /// The NGO user ID that accepted this donation (`null` if still open).
  final String? acceptedBy;

  /// Top recommended NGO IDs from the AI matching engine (Phase 5).
  final List<String> recommendedNgoIds;

  /// When the donation was marked as completed (null if not yet completed).
  final DateTime? completedAt;

  /// URL of the food image uploaded by the donor.
  final String? foodImageUrl;

  /// URLs of the proof images uploaded by the NGO after distribution.
  final List<String> proofImageUrls;

  /// Whether the donor has already rated this donation.
  final bool ratingGiven;

  /// Rating given by the donor (1–5), null if not yet rated.
  final int? rating;

  /// Reason for proof rejection by admin (if applicable).
  final String? rejectionReason;

  const DonationEntity({
    required this.id,
    required this.donorId,
    required this.foodType,
    this.foodCategory = 'cooked',
    required this.quantity,
    required this.pickupTime,
    this.expiresAt,
    this.urgencyLevel = 'medium',
    required this.location,
    this.latitude,
    this.longitude,
    this.status = 'open',
    this.acceptedBy,
    this.recommendedNgoIds = const [],
    this.completedAt,
    this.foodImageUrl,
    this.proofImageUrls = const [],
    this.ratingGiven = false,
    this.rating,
    this.rejectionReason,
  });

  /// Whether this donation has valid GPS coordinates.
  bool get hasCoordinates => latitude != null && longitude != null;

  /// Whether the food has expired.
  bool get isExpired => expiresAt != null && DateTime.now().isAfter(expiresAt!);

  /// Hours remaining until expiry (null if no expiry set).
  double? get hoursUntilExpiry {
    if (expiresAt == null) return null;
    return expiresAt!.difference(DateTime.now()).inMinutes / 60.0;
  }

  /// Whether this donation should be shown in discovery (Nearby list / Map).
  /// - Open (Not Expired): Always shown.
  /// - Open (Expired): Shown for 3 hours after expiry.
  /// - Completed: Shown for 3 hours after completion.
  bool get shouldShowInDiscovery {
    if (status == 'open') {
      if (!isExpired) return true;
      if (expiresAt == null) return true;
      final hoursSinceExpired = DateTime.now().difference(expiresAt!).inHours;
      return hoursSinceExpired < 3;
    }
    if (status == 'completed') {
      if (completedAt == null) return false;
      final hoursSinceCompleted = DateTime.now()
          .difference(completedAt!)
          .inHours;
      return hoursSinceCompleted < 3;
    }
    return false;
  }

  /// Immutability helper — returns a new instance with overridden fields.
  DonationEntity copyWith({
    String? id,
    String? donorId,
    String? foodType,
    String? foodCategory,
    String? quantity,
    DateTime? pickupTime,
    DateTime? expiresAt,
    String? urgencyLevel,
    String? location,
    double? latitude,
    double? longitude,
    String? status,
    String? acceptedBy,
    List<String>? recommendedNgoIds,
    DateTime? completedAt,
    String? foodImageUrl,
    List<String>? proofImageUrls,
    bool? ratingGiven,
    int? rating,
    String? rejectionReason,
  }) {
    return DonationEntity(
      id: id ?? this.id,
      donorId: donorId ?? this.donorId,
      foodType: foodType ?? this.foodType,
      foodCategory: foodCategory ?? this.foodCategory,
      quantity: quantity ?? this.quantity,
      pickupTime: pickupTime ?? this.pickupTime,
      expiresAt: expiresAt ?? this.expiresAt,
      urgencyLevel: urgencyLevel ?? this.urgencyLevel,
      location: location ?? this.location,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      status: status ?? this.status,
      acceptedBy: acceptedBy ?? this.acceptedBy,
      recommendedNgoIds: recommendedNgoIds ?? this.recommendedNgoIds,
      completedAt: completedAt ?? this.completedAt,
      foodImageUrl: foodImageUrl ?? this.foodImageUrl,
      proofImageUrls: proofImageUrls ?? this.proofImageUrls,
      ratingGiven: ratingGiven ?? this.ratingGiven,
      rating: rating ?? this.rating,
      rejectionReason: rejectionReason ?? this.rejectionReason,
    );
  }

  @override
  String toString() =>
      'DonationEntity(id: $id, foodType: $foodType, category: $foodCategory, '
      'urgency: $urgencyLevel, status: $status)';
}
