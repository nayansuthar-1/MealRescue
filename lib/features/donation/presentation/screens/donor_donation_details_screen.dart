/// **Presentation Layer – Donor Donation Details Screen**
///
/// Shows full details of a specific donation posted by the donor.
/// If accepted, shows the NGO details. Allows reporting the NGO.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:meal_rescue/core/utils/helpers.dart';
import 'package:meal_rescue/features/auth/presentation/providers/auth_providers.dart';
import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';
import 'package:meal_rescue/features/donation/presentation/providers/donation_providers.dart';
import 'package:meal_rescue/features/donation/presentation/widgets/star_rating_widget.dart';
import 'package:meal_rescue/features/report/presentation/providers/report_providers.dart';
import 'package:meal_rescue/features/donation/presentation/widgets/expiry_countdown_widget.dart';

import 'package:meal_rescue/core/widgets/remote_image_widget.dart';
import 'package:url_launcher/url_launcher.dart';

class DonorDonationDetailsScreen extends ConsumerWidget {
  final DonationEntity donation;

  const DonorDonationDetailsScreen({super.key, required this.donation});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final donationAsync = ref.watch(singleDonationProvider(this.donation.id));
    final donation = donationAsync.value ?? this.donation;

    final colorScheme = Theme.of(context).colorScheme;
    final currentUser = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Donation Details'),
        actions: [
          if (donation.acceptedBy != null && currentUser != null)
            IconButton(
              icon: const Icon(
                Icons.report_problem_outlined,
                color: Colors.redAccent,
              ),
              tooltip: 'Report NGO',
              onPressed: () => _showReportDialog(
                context,
                ref,
                currentUser.id,
                donation.acceptedBy!,
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header: Title & Status ────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Hero(
                    tag: 'food-title-detail-${donation.id}',
                    child: Material(
                      color: Colors.transparent,
                      child: Text(
                        donation.foodType,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _statusColor(donation.status).withAlpha(30),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    donation.status == 'received' ||
                            donation.status == 'pending_approval'
                        ? 'Distribution under process'
                        : Helpers.statusLabel(donation.status),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _statusColor(donation.status),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Image ────────────────────────────────────────────────
            if (donation.foodImageUrl != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: RemoteImageWidget(
                  imageUrl: donation.foodImageUrl!,
                  height: 250,
                  width: double.infinity,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
              const SizedBox(height: 20),
            ],

            // ── NGO Info Card (If Accepted) ──────────────────────────
            if (donation.acceptedBy != null) ...[
              Text(
                'Accepted By',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              _NgoDetailsCard(ngoId: donation.acceptedBy!),
              const SizedBox(height: 20),
            ],

            // ── Expiry Countdown Timer ───────────────────────────────
            if (donation.expiresAt != null) ...[
              ExpiryCountdownWidget(donation: donation),
              const SizedBox(height: 20),
            ],

            // ── Donation Details Section ─────────────────────────────
            Text(
              'Donation Info',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _DetailRow(
                      icon: Icons.category_outlined,
                      iconColor: Colors.teal,
                      label: 'Category',
                      value:
                          '${_categoryLabel(donation.foodCategory)} (${donation.urgencyLevel.toUpperCase()} Urgency)',
                    ),
                    const Divider(),
                    _DetailRow(
                      icon: Icons.production_quantity_limits,
                      iconColor: Colors.orange,
                      label: 'Quantity',
                      value: donation.quantity,
                    ),
                    const Divider(),
                    _DetailRow(
                      icon: Icons.schedule,
                      iconColor: Colors.blue,
                      label: 'Pickup Time',
                      value: Helpers.formatDateTime(donation.pickupTime),
                    ),
                    const Divider(),
                    _DetailRow(
                      icon: Icons.location_on_outlined,
                      iconColor: Colors.red,
                      label: 'Location',
                      value: donation.location,
                      onTap: () => Helpers.openMap(
                        donation.location,
                        donation.latitude,
                        donation.longitude,
                      ),
                    ),
                    if (donation.expiresAt != null) ...[
                      const Divider(),
                      _DetailRow(
                        icon: Icons.timer_outlined,
                        iconColor: Colors.deepOrange,
                        label: 'Expires',
                        value: Helpers.formatDateTime(donation.expiresAt!),
                        valueColor: Colors.red,
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // ── Proof of Distribution ──────────────────────────────
            if (donation.proofImageUrls.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(
                'Distribution Proofs',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 150,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: donation.proofImageUrls.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: RemoteImageWidget(
                              imageUrl: donation.proofImageUrls[index],
                              height: 150,
                              width: 150,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                            ),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: CircleAvatar(
                              radius: 18,
                              backgroundColor: Colors.black.withAlpha(100),
                              child: IconButton(
                                icon: const Icon(
                                  Icons.download,
                                  color: Colors.white,
                                  size: 18,
                                ),
                                onPressed: () async {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Preparing image for share menu...',
                                      ),
                                    ),
                                  );
                                  final String customShareText =
                                      'Meal Rescue Donation Proof\n'
                                      'Food: ${donation.foodCategory}\n'
                                      'Time: ${Helpers.formatDateTime(donation.pickupTime)}';

                                  final errorMsg = await Helpers.downloadImage(
                                    donation.proofImageUrls[index],
                                    shareText: customShareText,
                                  );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(
                                      context,
                                    ).hideCurrentSnackBar();
                                    if (errorMsg == null) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Share menu opened! Select "Save" or choose an app.',
                                          ),
                                        ),
                                      );
                                    } else {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(errorMsg),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                    }
                                  }
                                },
                                tooltip: 'Download',
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],

            // ── Proof Rejected Info (for donor) ────────────────────
            if (donation.status == 'accepted' &&
                donation.rejectionReason != null) ...[
              const SizedBox(height: 32),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Proof Rejected by Admin',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.red,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            donation.rejectionReason!,
                            style: TextStyle(
                              color: Colors.red.shade900,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'The NGO has been asked to re-upload clearer proof.',
                            style: TextStyle(
                              color: Colors.red.shade700,
                              fontSize: 12,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // ── Actions (Handover) ────────────────────────
            const SizedBox(height: 32),
            if (donation.status == 'accepted' &&
                donation.rejectionReason == null) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    final success = await ref
                        .read(markAsDeliveredProvider.notifier)
                        .mark(donation.id);
                    if (success && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Donation marked as delivered!'),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.outbox),
                  label: const Text('Mark as Delivered'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Cancel Donation?'),
                        content: const Text(
                          'Are you sure you want to cancel this donation pickup? The NGO will be notified.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('No, Keep it'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Yes, Cancel'),
                          ),
                        ],
                      ),
                    );

                    if (confirm != true) return;

                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Processing cancellation...'),
                        ),
                      );
                    }

                    final success = await ref
                        .read(cancelDonationByDonorProvider.notifier)
                        .cancel(donation.id);

                    if (context.mounted) {
                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      if (success) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Donation cancelled successfully.'),
                          ),
                        );
                        Navigator.pop(context);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Failed to cancel donation. Please try again.',
                            ),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Cancel Donation'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    foregroundColor: Colors.deepOrange.shade700,
                    side: BorderSide(color: Colors.deepOrange.shade200),
                  ),
                ),
              ),
            ],

            if (donation.status == 'open' ||
                (donation.status == 'accepted' &&
                    donation.rejectionReason == null)) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    // Show confirmation dialog before deleting
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Delete Donation?'),
                        content: const Text(
                          'Are you sure you want to permanently delete this donation post? This cannot be undone.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.red,
                            ),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    );

                    if (confirm == true && context.mounted) {
                      final success = await ref
                          .read(deleteDonationProvider.notifier)
                          .deleteDonation(donation.id);
                      if (success && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Donation deleted.')),
                        );
                        Navigator.pop(context); // Go back to donations list
                      }
                    }
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete Donation'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: Colors.red.shade50,
                    foregroundColor: Colors.red.shade700,
                    side: BorderSide(color: Colors.red.shade200),
                    elevation: 0,
                  ),
                ),
              ),
            ],

            if (donation.status == 'delivered')
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.hourglass_empty, color: Colors.orange),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Waiting for NGO to confirm delivery of the food.',
                        style: TextStyle(
                          color: Colors.orange.shade900,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            if (donation.status == 'received' ||
                donation.status == 'pending_approval')
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, color: Colors.blue),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        donation.status == 'pending_approval'
                            ? 'Distribution completed. Waiting for Admin Approval.'
                            : 'Distribution under process. NGO will upload proof once distributed.',
                        style: const TextStyle(
                          color: Colors.blue,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // ── Rating UI ──────────────────────────────────────────
            if (donation.status == 'completed') ...[
              Card(
                color: colorScheme.secondaryContainer,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: donation.ratingGiven
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Your Rating',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: colorScheme.onSecondaryContainer,
                              ),
                            ),
                            StarRatingWidget(rating: donation.rating ?? 0),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Rate this NGO',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: colorScheme.onSecondaryContainer,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Center(
                              child: StarRatingWidget(
                                rating: 0,
                                size: 40,
                                onRatingChanged: (newRating) async {
                                  if (donation.acceptedBy == null) return;
                                  final success = await ref
                                      .read(submitRatingProvider.notifier)
                                      .submit(
                                        donationId: donation.id,
                                        ngoId: donation.acceptedBy!,
                                        rating: newRating,
                                      );
                                  if (success && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Thank you for your rating!',
                                        ),
                                      ),
                                    );
                                    Navigator.pop(context);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ],
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  void _showReportDialog(
    BuildContext context,
    WidgetRef ref,
    String currentUserId,
    String ngoId,
  ) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Report NGO'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'If this NGO acted inappropriately or violated guidelines, please describe the issue so admins can investigate.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Reason for reporting...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              if (controller.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              final success = await ref
                  .read(submitReportProvider.notifier)
                  .submit(
                    reportedBy: currentUserId,
                    reportedUser: ngoId,
                    donationId: donation.id,
                    reason: controller.text.trim(),
                  );
              if (success && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Report submitted successfully to Admins.'),
                  ),
                );
              }
            },
            child: const Text('Submit Report'),
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'open':
        return Colors.green;
      case 'accepted':
      case 'delivered':
      case 'received':
        return Colors.orange;
      case 'pending_approval':
        return Colors.amber.shade800;
      case 'completed':
        return Colors.blue;
      default:
        return Colors.blueGrey;
    }
  }

  String _categoryLabel(String cat) {
    switch (cat) {
      case 'veg':
        return 'Veg';
      case 'non-veg':
        return 'Non-Veg';
      case 'packaged':
        return 'Packaged';
      case 'cooked':
        return 'Cooked';
      default:
        return cat;
    }
  }
}

class _NgoDetailsCard extends ConsumerWidget {
  final String ngoId;
  const _NgoDetailsCard({required this.ngoId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ngoAsync = ref.watch(userDetailsProvider(ngoId));

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ngoAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(24.0),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => const Padding(
          padding: EdgeInsets.all(16.0),
          child: Text('Failed to load NGO details'),
        ),
        data: (ngo) {
          if (ngo == null) {
            return const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text('NGO not found'),
            );
          }
          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                ClipOval(
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: ngo.photoUrl != null
                        ? RemoteImageWidget(
                            imageUrl: ngo.photoUrl!,
                            fit: BoxFit.cover,
                          )
                        : Container(
                            color: Theme.of(
                              context,
                            ).colorScheme.primaryContainer,
                            child: Center(
                              child: Text(
                                ngo.name.isEmpty
                                    ? '?'
                                    : ngo.name[0].toUpperCase(),
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ngo.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        ngo.email,
                        style: const TextStyle(color: Colors.grey),
                      ),
                      if (ngo.mobileNumber != null &&
                          ngo.mobileNumber!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        InkWell(
                          onTap: () async {
                            final Uri telLaunchUri = Uri(
                              scheme: 'tel',
                              path: ngo.mobileNumber,
                            );
                            if (await canLaunchUrl(telLaunchUri)) {
                              await launchUrl(telLaunchUri);
                            } else {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Could not open dialer'),
                                  ),
                                );
                              }
                            }
                          },
                          child: Row(
                            children: [
                              const Icon(
                                Icons.phone,
                                size: 14,
                                color: Colors.blue,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                ngo.mobileNumber!,
                                style: const TextStyle(
                                  color: Colors.blue,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.star, color: Colors.amber, size: 16),
                          const SizedBox(width: 4),
                          Text(
                            ngo.ratingCount > 0
                                ? '${ngo.averageRating.toStringAsFixed(1)} (${ngo.ratingCount} ratings)'
                                : 'No ratings yet',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      _RatingHistorySection(ngoId: ngoId),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String label;
  final String value;
  final Color? valueColor;
  final VoidCallback? onTap;

  const _DetailRow({
    required this.icon,
    this.iconColor,
    required this.label,
    required this.value,
    this.valueColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: iconColor ?? Theme.of(context).colorScheme.primary,
              size: 20,
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 100,
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: valueColor ?? (onTap != null ? Colors.blue : null),
                  decoration: onTap != null ? TextDecoration.underline : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RatingHistorySection extends ConsumerWidget {
  final String ngoId;
  const _RatingHistorySection({required this.ngoId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(ngoRatingHistoryProvider(ngoId));

    return historyAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (error, stackTrace) => const SizedBox.shrink(),
      data: (ratings) {
        if (ratings.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            const Text(
              'Recent Ratings',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 8),
            ...ratings
                .take(3)
                .map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        StarRatingWidget(rating: r.rating ?? 0, size: 12),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'for ${r.foodType}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
