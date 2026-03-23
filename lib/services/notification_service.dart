/// **Services Layer – Notification Service (Phase 4)**
///
/// Handles Firebase Cloud Messaging (FCM) initialization, token management,
/// foreground/background message handling, and local notification display.
///
/// Architecture:
///   - FCM handles push delivery from Cloud Functions
///   - flutter_local_notifications shows foreground banners
///   - Token is stored in Firestore user doc for server-side targeting
library;

import 'dart:convert';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:googleapis_auth/auth_io.dart';
import 'package:meal_rescue/features/profile/presentation/screens/notification_screen.dart';
import 'package:meal_rescue/main.dart';

/// Top-level background message handler (must be a top-level function).
/// Called when the app is in background or terminated.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Background messages are handled automatically by the system tray.
  // Add custom logic here if needed (e.g., local DB updates).
}

/// Centralized notification service — inject via Riverpod.
class NotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Android notification channel for high-importance alerts.
  static const _androidChannel = AndroidNotificationChannel(
    'meal_rescue_channel',
    'MealRescue Alerts',
    description:
        'Notifications for new donations, acceptances, and completions',
    importance: Importance.high,
  );

  // ── Initialization ─────────────────────────────────────────────────

  /// Initialize FCM + local notifications. Call once at app startup.
  Future<void> initialize() async {
    try {
      // 1. Request notification permission (Android 13+ / iOS)
      await _messaging.requestPermission(alert: true, badge: true, sound: true);

      // 2. Setup local notifications for foreground display
      await _setupLocalNotifications();

      // 3. Register background handler
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // 4. Listen for foreground messages
      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

      // 5. Listen for background messages (when app is in background but not terminated)
      FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationClick);

      // 6. Handle initial message (when app is launched from terminated state)
      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _handleNotificationClick(initialMessage);
      }

      // 7. Listen for token refresh
      _messaging.onTokenRefresh.listen(_handleTokenRefresh);
    } catch (e) {
      debugPrint('FCM initialization failed (likely missing Google Play Services): $e');
      // Still setup local notifications as they don't depend on FCM
      await _setupLocalNotifications();
    }
  }

  /// Setup flutter_local_notifications plugin.
  Future<void> _setupLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const initSettings = InitializationSettings(android: androidSettings);

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    // Create the Android notification channel
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_androidChannel);
  }

  // ── FCM Token Management ───────────────────────────────────────────

  /// Get the current FCM token and save it to the user's Firestore document.
  Future<String?> getAndSaveToken() async {
    try {
      final token = await _messaging.getToken();
      if (token != null) {
        await _saveTokenToFirestore(token);
      }
      return token;
    } catch (e) {
      return null;
    }
  }

  /// Handle token refresh — update Firestore with new token.
  Future<void> _handleTokenRefresh(String token) async {
    await _saveTokenToFirestore(token);
  }

  /// Persist the FCM token in the current user's Firestore document.
  Future<void> _saveTokenToFirestore(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      // 1. Scrub this token from any OTHER user documents to prevent push crossover
      final oldUsersWithToken = await _firestore
          .collection('users')
          .where('fcmToken', isEqualTo: token)
          .get();

      final batch = _firestore.batch();
      for (var doc in oldUsersWithToken.docs) {
        if (doc.id != user.uid) {
          batch.update(doc.reference, {'fcmToken': FieldValue.delete()});
        }
      }

      // 2. Set the token on the CURRENT user document
      batch.update(_firestore.collection('users').doc(user.uid), {
        'fcmToken': token,
      });

      await batch.commit();
    } catch (e) {
      debugPrint('Failed to save FCM token to Firestore: $e');
    }
  }

  /// Remove the FCM token on logout.
  Future<void> clearToken() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await _firestore.collection('users').doc(user.uid).update({
          'fcmToken': FieldValue.delete(),
        });
      }
      await _messaging.deleteToken();
    } catch (_) {
      // Best-effort cleanup
    }
  }

  // ── Foreground Message Handling ─────────────────────────────────────

  /// Display a local notification when a message arrives in the foreground.
  void _handleForegroundMessage(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null) return;

    _localNotifications.show(
      notification.hashCode,
      notification.title,
      notification.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannel.id,
          _androidChannel.name,
          channelDescription: _androidChannel.description,
          icon: '@mipmap/ic_launcher',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: message.data['donationId'],
    );
  }

  // ── Notification Tap Handling ───────────────────────────────────────

  /// Called when user taps a notification. Payload contains donationId.
  void _onNotificationTap(NotificationResponse response) {
    _navigateToNotifications();
  }

  /// Called when user taps an FCM notification in background/terminated state.
  void _handleNotificationClick(RemoteMessage message) {
    _navigateToNotifications();
  }

  /// Actual navigation logic using the global navigatorKey.
  void _navigateToNotifications() {
    navigatorKey.currentState?.push(
      MaterialPageRoute(builder: (_) => const NotificationScreen()),
    );
  }

  // ── Save User Location ─────────────────────────────────────────────

  /// Save user's current GPS location to Firestore for proximity queries.
  Future<void> saveUserLocation(double lat, double lng) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    await _firestore.collection('users').doc(user.uid).update({
      'latitude': lat,
      'longitude': lng,
    });
  }

  // ── Send Push Notification (Serverless V1 Firebase) ─────────────────────

  /// Trigger a push notification directly to Google FCM using bundled Service Account.
  Future<void> sendPushNotification({
    required String targetUserId,
    required String title,
    required String body,
    String type = 'general',
    String? relatedId,
  }) async {
    try {
      // 1. Get the target user's FCM token from Firestore
      final userDoc = await _firestore
          .collection('users')
          .doc(targetUserId)
          .get();
      final token = userDoc.data()?['fcmToken'] as String?;

      if (token == null || token.isEmpty) {
        debugPrint('Target user has no FCM token. Skipping push.');
        return;
      }

      // 2. Load Service Account details directly from assets
      final String serviceAccountJson = await rootBundle.loadString(
        'assets/service-account.json',
      );
      final ServiceAccountCredentials credentials =
          ServiceAccountCredentials.fromJson(serviceAccountJson);
      final scopes = ['https://www.googleapis.com/auth/firebase.messaging'];

      // 3. Obtain OAuth2 Token to talk to Google APIs natively
      final client = await clientViaServiceAccount(credentials, scopes);

      // Extract Project ID for the URL
      final map = jsonDecode(serviceAccountJson);
      final projectId = map['project_id'];

      // 4. Send exact pushed request natively to FCM V1 HTTP API
      final String backendUrl =
          'https://fcm.googleapis.com/v1/projects/$projectId/messages:send';

      final response = await client.post(
        Uri.parse(backendUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'message': {
            'token': token,
            'notification': {'title': title, 'body': body},
            'data': {
              'type': type,
              'donationId': relatedId ?? '',
              'objectId': relatedId ?? '',
            },
          },
        }),
      );

      client.close();

      if (response.statusCode == 200) {
        debugPrint('Successfully triggered Serverless Push via FCM v1!');
      } else {
        debugPrint(
          'Failed to trigger push: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      debugPrint('Error triggering push natively: $e');
    }
  }

  // ── Centralized In-App + Push Notification ─────────────────────────

  /// Saves a notification to Firestore (for the in-app list) and triggers
  /// an FCM push notification locally.
  Future<void> createAndPushNotification({
    required String targetUserId,
    required String title,
    required String body,
    required String type,
    String? relatedId,
  }) async {
    try {
      // 1. Save to Firestore for the in-app NotificationScreen
      await _firestore.collection('notifications').add({
        'userId': targetUserId,
        'title': title,
        'body': body,
        'type': type,
        'relatedId': relatedId,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // 2. Trigger FCM push notification
      await sendPushNotification(
        targetUserId: targetUserId,
        title: title,
        body: body,
        type: type,
        relatedId: relatedId,
      );
    } catch (e) {
      debugPrint('Failed to create and push notification: $e');
    }
  }
}
