/// **Domain Layer – Auth Repository Contract**
///
/// Repository *contracts* (abstract classes) live in the domain layer.
/// They define WHAT the app can do, without specifying HOW.
///
/// The data layer will provide concrete implementations (mock or real).
library;

import 'dart:async';
import 'package:meal_rescue/features/auth/domain/entities/user_entity.dart';

/// Contract for authentication-related operations.
abstract class AuthRepository {
  /// Log in with [email] and [password].
  ///
  /// Returns the authenticated [UserEntity] or `null` if login fails.
  Future<UserEntity?> login(String email, String password);

  /// Register a new user.
  ///
  /// [role] should be `'donor'` or `'ngo'`.
  /// Returns the newly created [UserEntity].
  Future<UserEntity> register({
    required String name,
    required String email,
    required String password,
    required String role,
    String? mobileNumber,
  });

  /// Log out the current user and clear persisted session data.
  Future<void> logout();

  /// Check whether a user session is currently active.
  Future<bool> isLoggedIn();

  /// Retrieve the currently logged-in user from local storage.
  ///
  /// Returns `null` if no session exists.
  Future<UserEntity?> getCurrentUser();

  /// Listen to real-time changes to the user's profile in the database.
  Stream<UserEntity?> watchUser(String uid);

  /// Updates the current user's profile (name, photo, or mobileNumber).
  Future<void> updateProfile({
    String? name,
    String? photoUrl,
    String? mobileNumber,
    bool clearPhoto = false,
  });

  /// Update the current user's password.
  Future<void> updatePassword(String newPassword);

  /// Send a password reset email using Firebase Auth.
  Future<void> sendPasswordResetEmail(String email);

  /// Sign in with Google.
  ///
  /// Provide [isLogin] to differentiate between sign-in and sign-up flows.
  /// Returns the authenticated [UserEntity] if the user already exists and it's a login.
  /// Returns `null` if the user is new (requires role selection) or cancelled.
  Future<UserEntity?> signInWithGoogle({required bool isLogin});

  /// Complete the registration for a new Google user.
  Future<UserEntity> completeGoogleRegistration({
    required String role,
    String? name,
    String? mobileNumber,
  });
}
