/// **Services Layer – User Lookup Provider**
///
/// Provides a way to fetch user names by ID from Firestore.
/// Used by donation cards to display donor/NGO names.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Fetches a user's display name by their ID from Firestore.
/// Returns the name or 'Unknown' if not found.
/// Usage: `ref.watch(userNameProvider('user-id'))`
final userNameProvider =
    FutureProvider.family<String, String>((ref, userId) async {
  if (userId.isEmpty) return 'Unknown';

  try {
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .get();

    if (doc.exists) {
      return doc.data()?['name'] as String? ?? 'Unknown';
    }
    return 'Unknown';
  } catch (_) {
    return 'Unknown';
  }
});
