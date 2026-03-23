/// **Presentation Layer – Auth Providers (Riverpod)**
///
/// State management for authentication flows.
/// Providers call the repository and expose state to the UI.
///
/// Phase 2: Error messages from Firebase are now properly surfaced
/// through the [authErrorProvider] so the UI can display them.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:meal_rescue/features/auth/domain/entities/user_entity.dart';
import 'package:meal_rescue/services/service_providers.dart';
import 'package:meal_rescue/services/notification_service.dart';

// ── Current user state ───────────────────────────────────────────────

/// Holds the currently logged-in user (or `null`).
///
/// This is a [StateNotifierProvider] so that login/logout actions
/// can update the state and the entire widget tree reacts.
final currentUserProvider =
    StateNotifierProvider<CurrentUserNotifier, UserEntity?>((ref) {
      return CurrentUserNotifier(ref);
    });

/// Manages the authenticated user state.
class CurrentUserNotifier extends StateNotifier<UserEntity?> {
  final Ref _ref;
  StreamSubscription<UserEntity?>? _userSub;

  CurrentUserNotifier(this._ref) : super(null);

  @override
  void dispose() {
    _userSub?.cancel();
    super.dispose();
  }

  void _listenToUserChanges(String uid) {
    _userSub?.cancel();
    final repo = _ref.read(authRepositoryProvider);
    _userSub = repo.watchUser(uid).listen((updatedUser) {
      if (mounted) {
        state = updatedUser;
        // Auto-logout if suspended or deleted from database while logged in
        if (updatedUser == null) {
          logout();
        }
      }
    });
  }

  /// Attempt login with the given credentials.
  ///
  /// Returns `true` if successful. Throws an [Exception] with a
  /// user-friendly message on failure (handled by the UI).
  Future<bool> login(String email, String password) async {
    final repo = _ref.read(authRepositoryProvider);
    final user = await repo.login(email, password);
    if (user != null) {
      state = user;
      _listenToUserChanges(user.id);
      return true;
    }
    return false;
  }

  /// Register a new user and log them in immediately.
  ///
  /// Throws an [Exception] if registration fails (e.g., email in use).
  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required String role,
    String? mobileNumber,
  }) async {
    final repo = _ref.read(authRepositoryProvider);
    final user = await repo.register(
      name: name,
      email: email,
      password: password,
      role: role,
      mobileNumber: mobileNumber,
    );
    state = user;
    _listenToUserChanges(user.id);
    return true;
  }

  /// Log out and clear state.
  Future<void> logout() async {
    _userSub?.cancel();
    state = null; // Set state to null immediately for instant UI reaction

    // Clear device notification token before logging out of Firebase Auth
    try {
      await NotificationService().clearToken();
    } catch (_) {}

    final repo = _ref.read(authRepositoryProvider);
    await repo.logout();
  }

  /// Update the current user's profile information.
  Future<void> updateProfile({
    String? name,
    String? photoUrl,
    String? mobileNumber,
    bool clearPhoto = false,
  }) async {
    final repo = _ref.read(authRepositoryProvider);
    await repo.updateProfile(
      name: name,
      photoUrl: photoUrl,
      mobileNumber: mobileNumber,
      clearPhoto: clearPhoto,
    );
  }

  /// Update the current user's password.
  Future<void> updatePassword(String newPassword) async {
    final repo = _ref.read(authRepositoryProvider);
    await repo.updatePassword(newPassword);
  }

  /// Sign in with Google.
  ///
  /// Returns `true` if the user already existed and is now logged in.
  /// Returns `false` if the user is new and needs to select a role.
  Future<bool> signInWithGoogle({required bool isLogin}) async {
    final repo = _ref.read(authRepositoryProvider);
    final user = await repo.signInWithGoogle(isLogin: isLogin);

    if (user != null) {
      state = user;
      _listenToUserChanges(user.id);
      return true;
    }
    return false;
  }

  /// Complete registration for a Google user after role selection.
  Future<void> completeGoogleRegistration({
    required String role,
    String? name,
    String? mobileNumber,
  }) async {
    final repo = _ref.read(authRepositoryProvider);
    final user = await repo.completeGoogleRegistration(
      role: role,
      name: name,
      mobileNumber: mobileNumber,
    );
    state = user;
    _listenToUserChanges(user.id);
  }

  /// Sends a password reset email using Firebase Auth.
  Future<void> sendPasswordResetEmail(String email) async {
    final repo = _ref.read(authRepositoryProvider);
    await repo.sendPasswordResetEmail(email);
  }

  /// Restore session on app start.
  ///
  /// Checks Firebase Auth state first, then falls back to SharedPreferences.
  Future<void> restoreSession() async {
    final repo = _ref.read(authRepositoryProvider);
    final user = await repo.getCurrentUser();
    state = user;
    if (user != null) {
      _listenToUserChanges(user.id);

      // Ensure FMC token is updated if they launched the app already logged in
      try {
        await NotificationService().getAndSaveToken();
      } catch (_) {}
    }
  }
}

// ── Loading / error state for auth actions ───────────────────────────

/// Tracks whether an auth action is in progress (for loading spinners).
final authLoadingProvider = StateProvider<bool>((ref) => false);

/// Holds the last auth error message (for displaying to the user).
final authErrorProvider = StateProvider<String?>((ref) => null);
