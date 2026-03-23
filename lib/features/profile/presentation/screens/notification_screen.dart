import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:meal_rescue/features/auth/presentation/providers/auth_providers.dart';
import 'package:meal_rescue/core/utils/helpers.dart';
import 'package:meal_rescue/features/donation/presentation/screens/donor_donation_details_screen.dart';
import 'package:meal_rescue/features/ngo/presentation/screens/ngo_donation_details_screen.dart';
import 'package:meal_rescue/features/donation/presentation/providers/donation_providers.dart';
import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';

class NotificationScreen extends ConsumerWidget {
  const NotificationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const Scaffold(body: Center(child: Text('Please login')));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          TextButton(
            onPressed: () => _markAllAsRead(user.id),
            child: const Text('Mark all as read'),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('notifications')
            .where('userId', isEqualTo: user.id)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = (snapshot.data?.docs ?? []).toList();

          // Sort locally to avoid needing a composite index (Phase 6 Fix)
          docs.sort((a, b) {
            final aTime =
                (a.data()['createdAt'] as Timestamp?)?.toDate() ??
                DateTime(2000);
            final bTime =
                (b.data()['createdAt'] as Timestamp?)?.toDate() ??
                DateTime(2000);
            return bTime.compareTo(aTime);
          });

          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.notifications_off_outlined,
                    size: 64,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'No notifications yet',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            itemCount: docs.length,
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemBuilder: (context, index) {
              final data = docs[index].data();
              final isRead = data['isRead'] as bool? ?? false;
              final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

              return Dismissible(
                key: ValueKey(
                  'dismiss-${docs[index].id}',
                ), // Use unique key for Dismissible
                direction: isRead
                    ? DismissDirection.endToStart
                    : DismissDirection.none,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  color: Colors.red.shade100,
                  child: const Icon(Icons.delete_outline, color: Colors.red),
                ),
                onDismissed: (_) =>
                    _deleteNotification(context, docs[index].id),
                child: ListTile(
                  key: ValueKey(docs[index].id),
                  leading: Stack(
                    children: [
                      CircleAvatar(
                        backgroundColor: _getIconColor(
                          data['type'] as String?,
                        ).withAlpha(30),
                        child: Icon(
                          _getIcon(data['type'] as String?),
                          color: _getIconColor(data['type'] as String?),
                        ),
                      ),
                      if (!isRead)
                        Positioned(
                          right: -2,
                          top: -2,
                          child: Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withAlpha(50),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  title: Text(
                    data['title'] as String? ?? 'Notification',
                    style: TextStyle(
                      fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(data['body'] as String? ?? ''),
                      if (createdAt != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            DateFormat.yMMMd().add_jm().format(createdAt),
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                    ],
                  ),
                  trailing: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: isRead
                          ? Colors.grey.withAlpha(50)
                          : Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: Icon(
                        Icons.close,
                        size: 14,
                        color: isRead ? Colors.black54 : Colors.transparent,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: isRead
                          ? () => _deleteNotification(context, docs[index].id)
                          : null,
                    ),
                  ),
                  onTap: () => _handleTap(context, ref, docs[index].id, data),
                  tileColor: isRead ? null : Colors.blue.withAlpha(10),
                ),
              );
            },
          );
        },
      ),
    );
  }

  IconData _getIcon(String? type) {
    switch (type) {
      case 'ngo_registration':
        return Icons.business_outlined;
      case 'donation_approval':
        return Icons.verified_outlined;
      case 'donation_nearby':
        return Icons.location_on_outlined;
      case 'handover_confirmation':
        return Icons.handshake_outlined;
      case 'account_approved':
        return Icons.check_circle_outline;
      case 'account_rejected':
        return Icons.error_outline;
      default:
        return Icons.notifications_outlined;
    }
  }

  Color _getIconColor(String? type) {
    switch (type) {
      case 'donation_nearby':
        return Colors.orange;
      case 'donation_approval':
      case 'account_approved':
        return Colors.green;
      case 'account_rejected':
        return Colors.red;
      default:
        return Colors.blue;
    }
  }

  void _handleTap(
    BuildContext context,
    WidgetRef ref,
    String docId,
    Map<String, dynamic> data,
  ) async {
    // 1. Mark as read
    await FirebaseFirestore.instance
        .collection('notifications')
        .doc(docId)
        .update({'isRead': true});

    final relatedId = data['relatedId'] as String?;
    final type = data['type'] as String?;

    if (relatedId == null) return;

    final user = ref.read(currentUserProvider);
    if (user == null) return;

    // Handle redirection to donation details
    try {
      // Don't show full loading, just fetch and navigate
      final donation = await ref.read(singleDonationProvider(relatedId).future);

      if (donation == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('This donation might have been deleted.'),
            ),
          );
        }
        return;
      }

      if (context.mounted) {
        if (user.role == 'donor') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => DonorDonationDetailsScreen(donation: donation),
            ),
          );
        } else if (user.role == 'ngo') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => NgoDonationDetailsScreen(donation: donation),
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Navigation error: $e')));
      }
    }
  }

  Future<void> _deleteNotification(BuildContext context, String docId) async {
    try {
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(docId)
          .delete();
      if (context.mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Notification removed'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to delete: $e')));
      }
    }
  }

  void _markAllAsRead(String userId) async {
    final batch = FirebaseFirestore.instance.batch();
    final unread = await FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .get();

    for (var doc in unread.docs) {
      batch.update(doc.reference, {'isRead': true});
    }
    await batch.commit();
  }
}
