/// **Services Layer – Notification Providers (Riverpod)**
///
/// Exposes notification service and state through Riverpod.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:meal_rescue/features/auth/presentation/providers/auth_providers.dart';
import 'package:meal_rescue/services/notification_service.dart';

/// Singleton provider for [NotificationService].
final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

/// Real-time stream of the current user's unread notification count.
final unreadNotificationsCountProvider = StreamProvider.autoDispose<int>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return Stream.value(0);

  return FirebaseFirestore.instance
      .collection('notifications')
      .where('userId', isEqualTo: user.id)
      .where('isRead', isEqualTo: false)
      .snapshots()
      .handleError((error, stack) {
        print('Error fetching unread count: $error');
        print(stack);
      })
      .map((snap) => snap.docs.length);
});
