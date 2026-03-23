/// **Domain Layer – User Entity (Phase 5)**
///
/// Entities live in the *domain* layer.  They are plain Dart classes
/// that represent core business concepts.  They have NO dependency on
/// Flutter, Firebase, or any external package.
///
/// The [UserEntity] describes a user of the MealRescue app.
/// A user is either a **donor** (restaurant/individual) or an **ngo**.
///
/// Phase 5: Added NGO-specific fields for AI matching and reliability.
library;

class UserEntity {
  /// Unique identifier (UUID in mock, Firebase UID in production).
  final String id;

  /// Display name of the user / organisation.
  final String name;

  /// Email address used for login.
  final String email;

  /// Mobile number of the user.
  final String? mobileNumber;

  /// Role: `'donor'` or `'ngo'`.
  final String role;

  /// URL to the user's profile picture (Phase 5).
  final String? photoUrl;

  // ── NGO-specific fields (Phase 5) ────────────────────────────────

  /// Maximum donations per day this NGO can handle.
  final int capacityPerDay;

  /// Number of donations accepted today (reset daily by Cloud Functions).
  final int acceptedTodayCount;

  /// Preferred food categories: ['veg', 'non-veg', 'packaged', 'cooked'].
  final List<String> preferredFoodCategories;

  /// Reliability score (0.0 to 1.0) — tracks completion rate.
  final double reliabilityScore;

  /// Total number of donations this NGO has accepted.
  final int totalAccepted;

  /// Total number of donations this NGO has completed.
  final int totalCompleted;

  /// GPS latitude of the NGO's base location.
  final double? latitude;

  /// GPS longitude of the NGO's base location.
  final double? longitude;

  /// Whether this user is suspended by admin.
  final bool isSuspended;

  /// Whether this NGO is approved by admin (donors are auto-approved).
  final bool isApproved;

  /// Total sum of all ratings given to this NGO (Phase 5).
  final double ratingSum;

  /// Total count of ratings given to this NGO (Phase 5).
  final int ratingCount;

  const UserEntity({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.mobileNumber,
    this.capacityPerDay = 10,
    this.acceptedTodayCount = 0,
    this.preferredFoodCategories = const [],
    this.reliabilityScore = 0.5,
    this.totalAccepted = 0,
    this.totalCompleted = 0,
    this.latitude,
    this.longitude,
    this.isSuspended = false,
    this.isApproved = true,
    this.photoUrl,
    this.ratingSum = 0.0,
    this.ratingCount = 0,
  });

  /// Whether this user is an NGO.
  bool get isNgo => role == 'ngo';

  /// Whether this user is a donor.
  bool get isDonor => role == 'donor';

  /// Remaining capacity for today.
  int get remainingCapacity =>
      (capacityPerDay - acceptedTodayCount).clamp(0, capacityPerDay);

  /// Whether the NGO has capacity to accept more donations today.
  bool get hasCapacity => remainingCapacity > 0;

  /// Whether the NGO has GPS coordinates.
  bool get hasCoordinates => latitude != null && longitude != null;

  /// Calculate average rating (0 to 5).
  double get averageRating => ratingCount > 0 ? ratingSum / ratingCount : 0.0;

  /// Create a copy with optional field overrides (immutability helper).
  UserEntity copyWith({
    String? id,
    String? name,
    String? email,
    String? mobileNumber,
    String? role,
    int? capacityPerDay,
    int? acceptedTodayCount,
    List<String>? preferredFoodCategories,
    double? reliabilityScore,
    int? totalAccepted,
    int? totalCompleted,
    double? latitude,
    double? longitude,
    bool? isSuspended,
    bool? isApproved,
    String? photoUrl,
    double? ratingSum,
    int? ratingCount,
  }) {
    return UserEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      mobileNumber: mobileNumber ?? this.mobileNumber,
      role: role ?? this.role,
      capacityPerDay: capacityPerDay ?? this.capacityPerDay,
      acceptedTodayCount: acceptedTodayCount ?? this.acceptedTodayCount,
      preferredFoodCategories:
          preferredFoodCategories ?? this.preferredFoodCategories,
      reliabilityScore: reliabilityScore ?? this.reliabilityScore,
      totalAccepted: totalAccepted ?? this.totalAccepted,
      totalCompleted: totalCompleted ?? this.totalCompleted,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      isSuspended: isSuspended ?? this.isSuspended,
      isApproved: isApproved ?? this.isApproved,
      photoUrl: photoUrl ?? this.photoUrl,
      ratingSum: ratingSum ?? this.ratingSum,
      ratingCount: ratingCount ?? this.ratingCount,
    );
  }

  @override
  String toString() =>
      'UserEntity(id: $id, name: $name, email: $email, mobileNumber: $mobileNumber, role: $role, '
      'reliability: $reliabilityScore)';
}
