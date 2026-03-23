/// App-wide constants used throughout the MealRescue application.
///
/// Centralizing constants avoids "magic strings" scattered in the codebase
/// and makes future changes easy — update once, applied everywhere.
library;

class AppConstants {
  // Prevent instantiation
  AppConstants._();

  /// Application name displayed in the UI.
  static const String appName = 'MealRescue';

  /// Tagline used on splash / login screens.
  static const String tagline = 'Save Food. Feed Lives.';

  /// SharedPreferences key for persisting the logged-in user ID.
  static const String prefUserId = 'user_id';

  /// SharedPreferences key for persisting the user role (donor / ngo).
  static const String prefUserRole = 'user_role';

  /// SharedPreferences key for persisting the user name.
  static const String prefUserName = 'user_name';

  /// SharedPreferences key for persisting the user email.
  static const String prefUserEmail = 'user_email';

  /// SharedPreferences key to track whether user is logged in.
  static const String prefIsLoggedIn = 'is_logged_in';

  // ── Donation status values ──────────────────────────────────────────

  /// The donation is available for NGOs to accept.
  static const String statusOpen = 'open';

  /// An NGO has accepted the donation.
  static const String statusAccepted = 'accepted';

  /// The donation has been picked up / delivered.
  static const String statusCompleted = 'completed';

  // ── Roles ───────────────────────────────────────────────────────────

  /// Role identifier for a food donor (restaurant / individual).
  static const String roleDonor = 'donor';

  /// Role identifier for a receiving NGO.
  static const String roleNgo = 'ngo';
}
