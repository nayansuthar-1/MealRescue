/// **Data Layer – Firebase Auth Repository**
///
/// Real implementation of [AuthRepository] using Firebase Auth + Firestore.
///
/// Flow:
///   login  → FirebaseAuth.signInWithEmailAndPassword → fetch user doc
///   register → FirebaseAuth.createUser → write user doc to Firestore
///   logout → FirebaseAuth.signOut + clear SharedPreferences
///   getCurrentUser → check FirebaseAuth.currentUser → fetch Firestore doc
library;

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:meal_rescue/core/constants/app_constants.dart';
import 'package:meal_rescue/features/auth/domain/entities/user_entity.dart';
import 'package:meal_rescue/features/auth/domain/repositories/auth_repository.dart';
import 'package:meal_rescue/services/notification_service.dart';
import 'package:meal_rescue/services/location_service.dart';

class FirebaseAuthRepository implements AuthRepository {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final NotificationService _notificationService = NotificationService();
  final LocationService _locationService = LocationService();

  /// Reference to the "users" collection in Firestore.
  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      _firestore.collection('users');

  @override
  Stream<UserEntity?> watchUser(String uid) {
    return _usersCollection.doc(uid).snapshots().map((doc) {
      if (doc.exists && doc.data() != null) {
        return _userFromData(uid, doc.data()!);
      }
      return null;
    });
  }

  // ── AuthRepository implementation ──────────────────────────────────

  @override
  Future<UserEntity?> login(String email, String password) async {
    try {
      // 1. Authenticate with Firebase Auth
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );

      final firebaseUser = credential.user;
      if (firebaseUser == null) return null;

      // 2. Fetch the user profile (including role) from Firestore
      final doc = await _usersCollection.doc(firebaseUser.uid).get();
      if (!doc.exists) return null;

      final data = doc.data()!;
      final user = _userFromData(firebaseUser.uid, data);

      // 3. Persist session locally for fast app startup
      await _saveSession(user);

      // 4. Save FCM token + location to Firestore (Phase 4)
      await _saveFcmTokenAndLocation();

      return user;
    } on FirebaseAuthException catch (e) {
      // Re-throw with a user-friendly message
      throw Exception(_mapAuthError(e.code));
    } catch (e) {
      throw Exception('Login failed: $e');
    }
  }

  @override
  Future<UserEntity> register({
    required String name,
    required String email,
    required String password,
    required String role,
    String? mobileNumber,
  }) async {
    try {
      // 1. Create the user in Firebase Auth
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password.trim(),
      );

      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw Exception('Registration failed: no user returned');
      }

      // 2. Build the user entity
      final isNgo = role == 'ngo';
      final user = UserEntity(
        id: firebaseUser.uid,
        name: name.trim(),
        email: email.trim(),
        role: role,
        mobileNumber: mobileNumber,
        isApproved: !isNgo, // Donors auto-approved, NGOs need admin approval
      );

      // 3. Store the user profile in Firestore (including role)
      await _usersCollection.doc(firebaseUser.uid).set({
        'id': firebaseUser.uid,
        'name': name.trim(),
        'email': email.trim(),
        'role': role,
        'mobileNumber': mobileNumber,
        'isApproved': !isNgo,
        'isSuspended': false,
        'photoUrl': null,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // 4. Persist session locally
      await _saveSession(user);

      // 5. Save FCM token + location to Firestore (Phase 4)
      await _saveFcmTokenAndLocation();

      // 6. If NGO, create application and notify admin (Previously in NgoPaymentScreen)
      if (isNgo) {
        await _firestore.collection('ngo_applications').add({
          'ngoId': firebaseUser.uid,
          'ngoName': name.trim(),
          'ngoEmail': email.trim(),
          'status': 'pending',
          'submittedAt': FieldValue.serverTimestamp(),
        });

        await _firestore.collection('notifications').add({
          'type': 'ngo_registration',
          'title': 'New NGO Registration',
          'body':
              '${name.trim()} (${email.trim()}) has registered and is pending approval.',
          'userId': firebaseUser.uid,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      return user;
    } on FirebaseAuthException catch (e) {
      throw Exception(_mapAuthError(e.code));
    } catch (e) {
      throw Exception('Registration failed: $e');
    }
  }

  @override
  Future<void> logout() async {
    try {
      // Perform cleanup in parallel for speed
      final GoogleSignIn googleSignIn = GoogleSignIn();
      await Future.wait([
        _notificationService.clearToken(),
        _auth.signOut(),
        (await googleSignIn.isSignedIn())
            ? googleSignIn.signOut()
            : Future.value(),
        SharedPreferences.getInstance().then((prefs) => prefs.clear()),
      ]);
    } catch (e) {
      debugPrint('Logout Error: $e');
      // Even if some part fails, we want the app to move on
    }
  }

  @override
  Future<bool> isLoggedIn() async {
    // Check Firebase Auth state first, fallback to local prefs
    if (_auth.currentUser != null) return true;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppConstants.prefIsLoggedIn) ?? false;
  }

  @override
  Future<UserEntity?> getCurrentUser() async {
    try {
      final firebaseUser = _auth.currentUser;

      if (firebaseUser != null) {
        // User is signed in — fetch their profile from Firestore
        final doc = await _usersCollection.doc(firebaseUser.uid).get();
        if (doc.exists) {
          final data = doc.data()!;
          final user = _userFromData(firebaseUser.uid, data);
          await _saveSession(user);
          return user;
        }
      }

      // Fallback: try restoring from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final isLoggedIn = prefs.getBool(AppConstants.prefIsLoggedIn) ?? false;
      if (!isLoggedIn) return null;

      return UserEntity(
        id: prefs.getString(AppConstants.prefUserId) ?? '',
        name: prefs.getString(AppConstants.prefUserName) ?? '',
        email: prefs.getString(AppConstants.prefUserEmail) ?? '',
        role: prefs.getString(AppConstants.prefUserRole) ?? '',
        mobileNumber: prefs.getString('user_mobile_number'),
        photoUrl: prefs.getString('user_photo_url'),
      );
    } catch (e) {
      return null;
    }
  }

  @override
  Future<void> updateProfile({
    String? name,
    String? photoUrl,
    String? mobileNumber,
    bool clearPhoto = false,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No user is currently logged in.');

    final Map<String, dynamic> updates = {};
    if (name != null && name.trim().isNotEmpty) {
      updates['name'] = name.trim();
    }
    if (clearPhoto) {
      updates['photoUrl'] = null;
    } else if (photoUrl != null) {
      updates['photoUrl'] = photoUrl;
    }
    if (mobileNumber != null) {
      updates['mobileNumber'] = mobileNumber;
    }

    if (updates.isNotEmpty) {
      updates['updatedAt'] = FieldValue.serverTimestamp();
      final docRef = _usersCollection.doc(user.uid);
      await docRef.update(updates);

      // Fetch updated data and refresh local session (Phase 6 Fix)
      final updatedDoc = await docRef.get();
      if (updatedDoc.exists) {
        final updatedUser = _userFromData(user.uid, updatedDoc.data()!);
        await _saveSession(updatedUser);
      }
    }
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('No user is currently logged in.');

    try {
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw Exception(_mapAuthError(e.code));
    } catch (e) {
      throw Exception('Failed to update password: $e');
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      // Trigger Firebase Auth password reset email directly.
      // We cannot check Firestore here because the user is not authenticated yet.
      // If the email doesn't exist, Firebase Auth will throw an error (or silently succeed depending on project settings to prevent email enumeration).
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw Exception(_mapAuthError(e.code));
    } catch (e) {
      throw Exception('Failed to send reset email: $e');
    }
  }

  @override
  Future<UserEntity?> signInWithGoogle({required bool isLogin}) async {
    try {
      // Disconnect first to force the account picker each time
      final GoogleSignIn googleSignIn = GoogleSignIn();
      if (await googleSignIn.isSignedIn()) {
        await googleSignIn.signOut();
      }

      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) return null;

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );
      final firebaseUser = userCredential.user;
      if (firebaseUser == null) return null;

      // Check if user exists in Firestore
      final doc = await _usersCollection.doc(firebaseUser.uid).get();

      if (isLogin) {
        if (doc.exists) {
          // Login intent & existing user -> Success
          final data = doc.data()!;
          final user = _userFromData(firebaseUser.uid, data);
          await _saveSession(user);
          await _saveFcmTokenAndLocation();
          return user;
        } else {
          // Login intent & new user -> Throw error
          await _auth.signOut();
          await googleSignIn.signOut();
          throw Exception(
            'No account found for this Google email. Please sign up first.',
          );
        }
      } else {
        if (doc.exists) {
          // Signup intent & existing user -> Throw error
          await _auth.signOut();
          await googleSignIn.signOut();
          throw Exception(
            'An account with this Google email already exists. Please log in.',
          );
        } else {
          // Signup intent & new user -> Return null to trigger role selection
          return null;
        }
      }
    } catch (e, stack) {
      debugPrint('Google Sign-In Error: $e');
      debugPrint('Stack Trace: $stack');

      String message = 'Google Sign-In failed.';
      if (e.toString().contains('sign_in_failed')) {
        message +=
            ' Please check if Google Sign-In is enabled in Firebase Console and SHA-1 is added.';
      } else if (e.toString().contains('network_error')) {
        message += ' Network error. Please check your connection.';
      }

      throw Exception('$message ($e)');
    }
  }

  @override
  Future<UserEntity> completeGoogleRegistration({
    required String role,
    String? name,
    String? mobileNumber,
  }) async {
    try {
      final firebaseUser = _auth.currentUser;
      if (firebaseUser == null) throw Exception('No authenticated user found.');

      final isNgo = role == 'ngo';
      final userName = name ?? firebaseUser.displayName ?? 'New User';
      final user = UserEntity(
        id: firebaseUser.uid,
        name: userName,
        email: firebaseUser.email ?? '',
        role: role,
        mobileNumber: mobileNumber,
        photoUrl: firebaseUser.photoURL,
        isApproved: !isNgo,
      );

      await _usersCollection.doc(firebaseUser.uid).set({
        'id': firebaseUser.uid,
        'name': user.name,
        'email': user.email,
        'role': role,
        'mobileNumber': mobileNumber,
        'isApproved': !isNgo,
        'isSuspended': false,
        'photoUrl': user.photoUrl,
        'createdAt': FieldValue.serverTimestamp(),
      });

      await _saveSession(user);
      await _saveFcmTokenAndLocation();

      // 3. If NGO, create application and notify admin (Previously in NgoPaymentScreen)
      if (isNgo) {
        await _firestore.collection('ngo_applications').add({
          'ngoId': firebaseUser.uid,
          'ngoName': user.name,
          'ngoEmail': user.email,
          'status': 'pending',
          'submittedAt': FieldValue.serverTimestamp(),
        });

        await _firestore.collection('notifications').add({
          'type': 'ngo_registration',
          'title': 'New NGO Registration',
          'body':
              '${user.name} (${user.email}) has registered and is pending approval.',
          'userId': firebaseUser.uid,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      return user;
    } catch (e) {
      throw Exception('Failed to complete registration: $e');
    }
  }

  // ── Private helpers ─────────────────────────────────────────────────

  /// Persist essential user data so the session survives app restarts.
  Future<void> _saveSession(UserEntity user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.prefIsLoggedIn, true);
    await prefs.setString(AppConstants.prefUserId, user.id);
    await prefs.setString(AppConstants.prefUserName, user.name);
    await prefs.setString(AppConstants.prefUserEmail, user.email);
    await prefs.setString(AppConstants.prefUserRole, user.role);
    if (user.mobileNumber != null) {
      await prefs.setString('user_mobile_number', user.mobileNumber!);
    } else {
      await prefs.remove('user_mobile_number');
    }
    if (user.photoUrl != null) {
      await prefs.setString('user_photo_url', user.photoUrl!);
    } else {
      await prefs.remove('user_photo_url');
    }
  }

  /// Maps Firebase Auth error codes to user-friendly messages.
  String _mapAuthError(String code) {
    switch (code) {
      case 'user-not-found':
        return 'No account found with this email.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'email-already-in-use':
        return 'This email is already registered.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'invalid-email':
        return 'Invalid email address.';
      case 'invalid-credential':
        return 'Invalid email or password.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      default:
        return 'Authentication error: $code';
    }
  }

  /// Save FCM token and user GPS location to Firestore.
  /// Called after successful login/register.
  Future<void> _saveFcmTokenAndLocation() async {
    try {
      // Save FCM token for push notifications
      await _notificationService.getAndSaveToken();

      // Save user's current location for proximity queries
      final position = await _locationService.getCurrentPosition();
      if (position != null) {
        await _notificationService.saveUserLocation(
          position.latitude,
          position.longitude,
        );
      }
    } catch (_) {
      // Non-critical: don't block login if token/location save fails
    }
  }

  /// Parse a [UserEntity] from Firestore document data (Phase 5).
  /// Includes NGO-specific fields for AI matching.
  UserEntity _userFromData(String uid, Map<String, dynamic> data) {
    return UserEntity(
      id: uid,
      name: data['name'] as String? ?? '',
      email: data['email'] as String? ?? '',
      mobileNumber: data['mobileNumber'] as String?,
      role: data['role'] as String? ?? '',
      capacityPerDay: (data['capacityPerDay'] as num?)?.toInt() ?? 10,
      acceptedTodayCount: (data['acceptedTodayCount'] as num?)?.toInt() ?? 0,
      preferredFoodCategories:
          (data['preferredFoodCategories'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      reliabilityScore: (data['reliabilityScore'] as num?)?.toDouble() ?? 0.5,
      totalAccepted: (data['totalAccepted'] as num?)?.toInt() ?? 0,
      totalCompleted: (data['totalCompleted'] as num?)?.toInt() ?? 0,
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      isSuspended: data['isSuspended'] as bool? ?? false,
      isApproved: data['isApproved'] as bool? ?? true,
      photoUrl: data['photoUrl'] as String?,
      ratingSum: (data['ratingSum'] as num?)?.toDouble() ?? 0.0,
      ratingCount: (data['ratingCount'] as num?)?.toInt() ?? 0,
    );
  }
}
