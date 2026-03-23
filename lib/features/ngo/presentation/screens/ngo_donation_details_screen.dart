/// **Presentation Layer – NGO Donation Details Screen**
///
/// Shows full details of a specific donation from the NGO perspective.
/// Shows donor info, food details.
/// Features: Accept Donation (if open), Complete with Proof (if accepted), Report Donor.
library;

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:meal_rescue/core/utils/helpers.dart';
import 'package:meal_rescue/features/auth/presentation/providers/auth_providers.dart';
import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';
import 'package:meal_rescue/features/donation/presentation/providers/donation_providers.dart';
import 'package:meal_rescue/features/report/presentation/providers/report_providers.dart';
import 'package:meal_rescue/features/donation/presentation/widgets/expiry_countdown_widget.dart';

import 'package:meal_rescue/core/widgets/remote_image_widget.dart';
import 'package:url_launcher/url_launcher.dart';

class NgoDonationDetailsScreen extends ConsumerStatefulWidget {
  final DonationEntity donation;
  final double? distance;

  const NgoDonationDetailsScreen({
    super.key,
    required this.donation,
    this.distance,
  });

  @override
  ConsumerState<NgoDonationDetailsScreen> createState() =>
      _NgoDonationDetailsScreenState();
}

class _NgoDonationDetailsScreenState
    extends ConsumerState<NgoDonationDetailsScreen> {
  final List<File> _proofImages = [];
  final _picker = ImagePicker();
  bool _isUploading = false;

  Future<void> _pickImage(ImageSource source) async {
    if (_proofImages.length >= 5) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Maximum 5 images allowed')));
      return;
    }

    final pickedFile = await _picker.pickImage(source: source);

    if (pickedFile != null) {
      setState(() => _proofImages.add(File(pickedFile.path)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final donationAsync = ref.watch(singleDonationProvider(widget.donation.id));
    final donation = donationAsync.value ?? widget.donation;

    final currentUser = ref.watch(currentUserProvider);
    final colorScheme = Theme.of(context).colorScheme;

    final isCompleted = donation.status == 'completed';
    final isPendingApproval = donation.status == 'pending_approval';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Donation Details'),
        actions: [
          if (currentUser != null)
            IconButton(
              icon: const Icon(
                Icons.report_problem_outlined,
                color: Colors.amber,
              ),
              tooltip: 'Report Donor',
              onPressed: () => _showReportDialog(
                context,
                ref,
                currentUser.id,
                donation.donorId,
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
                    isCompleted
                        ? 'Completed'
                        : (isPendingApproval
                              ? 'Pending Approval'
                              : Helpers.statusLabel(donation.status)),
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

            // ── Distance & Urgency Badges ────────────────────────────
            Row(
              children: [
                _UrgencyBadge(level: donation.urgencyLevel),
                const SizedBox(width: 8),
                if (widget.distance != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.tertiaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${widget.distance!.toStringAsFixed(1)} km away',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onTertiaryContainer,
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

            // ── Donor Info Card ──────────────────────────
            Text(
              'Donor',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            _DonorDetailsCard(donorId: donation.donorId),
            const SizedBox(height: 20),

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
                      value: _categoryLabel(donation.foodCategory),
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
                        valueColor: donation.isExpired ? Colors.red : null,
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // ── Action: Accept Donation (If Open & Not Expired) ──────────
            if (donation.status == 'open') ...[
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: donation.isExpired
                      ? null
                      : () async {
                          if (currentUser?.isSuspended == true) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Your account is suspended.'),
                                backgroundColor: Colors.red,
                              ),
                            );
                            return;
                          }
                          if (currentUser?.isApproved == false) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Your NGO is pending approval.'),
                                backgroundColor: Colors.amber,
                              ),
                            );
                            return;
                          }

                          final success = await ref
                              .read(acceptDonationProvider.notifier)
                              .accept(donation.id, currentUser!.id);

                          if (success && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Donation accepted!'),
                                backgroundColor: Colors.green,
                              ),
                            );
                            Navigator.pop(context);
                          }
                        },
                  icon: Icon(
                    donation.isExpired
                        ? Icons.timer_off_outlined
                        : Icons.handshake_outlined,
                  ),
                  label: Text(
                    donation.isExpired ? 'Donation Expired' : 'Accept Donation',
                  ),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ],

            // ── Action: Cancel Pickup (If Accepted By Current NGO) ─────
            if (donation.status == 'accepted' &&
                donation.acceptedBy == currentUser?.id) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Cancel Pickup?'),
                        content: const Text(
                          'Are you sure you want to cancel this pickup? This will return the donation to the open pool for other NGOs.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Keep'),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.red,
                            ),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Cancel Pickup'),
                          ),
                        ],
                      ),
                    );

                    if (confirm == true && context.mounted) {
                      final success = await ref
                          .read(cancelPickupByNgoProvider.notifier)
                          .cancelPickup(donation.id);
                      if (success && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Pickup cancelled. Donation is open again.',
                            ),
                          ),
                        );
                        Navigator.pop(context);
                      }
                    }
                  },
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Cancel Pickup'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    foregroundColor: Colors.red.shade700,
                    side: BorderSide(color: Colors.red.shade200),
                  ),
                ),
              ),
            ],

            // ── Handover Actions ───────────────────
            if (donation.status == 'accepted') ...[
              const SizedBox(height: 32),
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
                    const Icon(Icons.info_outline, color: Colors.orange),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Waiting for Donor to mark the food as delivered.',
                        style: TextStyle(
                          color: Colors.orange.shade900,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (donation.status == 'delivered') ...[
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    final success = await ref
                        .read(confirmReceiptProvider.notifier)
                        .confirm(donation.id);
                    if (success && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Delivery confirmed!'),
                          backgroundColor: Colors.green,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.check_circle_outlined),
                  label: const Text('Confirm Delivery'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ],

            // ── Proof of Distribution Upload (If Accepted) ───────────
            if (donation.status == 'received') ...[
              const SizedBox(height: 24),
              Text(
                'Complete Delivery',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Card(
                color: colorScheme.surfaceContainerHighest.withAlpha(100),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (donation.rejectionReason != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline,
                                color: Colors.red,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Proof Rejected',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.red,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      donation.rejectionReason!,
                                      style: TextStyle(
                                        color: Colors.red.shade900,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      const Text(
                        'Upload at least 2 photos proving distribution (up to 5).',
                        style: TextStyle(fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 16),

                      // ── Picked Images List ──
                      if (_proofImages.isNotEmpty) ...[
                        SizedBox(
                          height: 100,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount:
                                _proofImages.length +
                                (_proofImages.length < 5 ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index == _proofImages.length) {
                                return _buildAddMoreButton();
                              }
                              final file = _proofImages[index];
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.file(
                                        file,
                                        height: 100,
                                        width: 100,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    Positioned(
                                      top: 2,
                                      right: 2,
                                      child: GestureDetector(
                                        onTap: () => setState(
                                          () => _proofImages.removeAt(index),
                                        ),
                                        child: const CircleAvatar(
                                          radius: 10,
                                          backgroundColor: Colors.black54,
                                          child: Icon(
                                            Icons.close,
                                            size: 12,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 16),
                      ] else ...[
                        Row(
                          children: [
                            Expanded(
                              child: _buildPickerButton(
                                ImageSource.camera,
                                'Camera',
                                Icons.camera_alt_outlined,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildPickerButton(
                                ImageSource.gallery,
                                'Gallery',
                                Icons.image_outlined,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],

                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: (_proofImages.length < 2 || _isUploading)
                              ? null
                              : () async {
                                  setState(() => _isUploading = true);
                                  final success = await ref
                                      .read(completeDonationProvider.notifier)
                                      .complete(donation.id, _proofImages);

                                  if (mounted) {
                                    setState(() => _isUploading = false);
                                  }

                                  if (success && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Donation marked as pending for admin approval!',
                                        ),
                                        backgroundColor: Colors.green,
                                      ),
                                    );
                                    Navigator.pop(context);
                                  } else if (context.mounted) {
                                    final error = ref
                                        .read(completeDonationProvider)
                                        .error;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Submission failed: ${error ?? "Unknown error"}',
                                        ),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                },
                          icon: _isUploading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.check_circle_outline),
                          label: Text(
                            _isUploading
                                ? 'Uploading...'
                                : 'Submit Proof & Complete',
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                      if (_proofImages.isNotEmpty && _proofImages.length < 2)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            'Please add at least 2 photos.',
                            style: TextStyle(color: Colors.red, fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ] else if (donation.proofImageUrls.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(
                isPendingApproval
                    ? 'Submitted Proofs (Awaiting Approval)'
                    : 'Distribution Proofs',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: isPendingApproval
                      ? Colors.amber.shade900
                      : Colors.green,
                  fontWeight: FontWeight.bold,
                ),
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
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildAddMoreButton() {
    return GestureDetector(
      onTap: () {
        showModalBottomSheet(
          context: context,
          builder: (ctx) => SafeArea(
            child: Wrap(
              children: [
                ListTile(
                  leading: const Icon(Icons.camera_alt),
                  title: const Text('Camera'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickImage(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library),
                  title: const Text('Gallery'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickImage(ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        );
      },
      child: Container(
        width: 100,
        height: 100,
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Colors.grey.shade400,
            style: BorderStyle.none,
          ),
        ),
        child: const Icon(Icons.add_a_photo, color: Colors.grey),
      ),
    );
  }

  Widget _buildPickerButton(ImageSource source, String label, IconData icon) {
    return OutlinedButton.icon(
      onPressed: () => _pickImage(source),
      icon: Icon(icon),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _showReportDialog(
    BuildContext context,
    WidgetRef ref,
    String currentUserId,
    String donorId,
  ) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Report Donor'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'If this donor posted inappropriate content or violated guidelines, please describe the issue.',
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
                    reportedUser: donorId,
                    donationId: widget.donation.id,
                    reason: controller.text.trim(),
                  );
              if (success && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Report submitted successfully to Admins.'),
                  ),
                );
              } else if (!success && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Failed to submit report. Please try again.'),
                    backgroundColor: Colors.red,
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
    if (status == 'pending_approval') return Colors.amber.shade800;
    switch (status) {
      case 'open':
        return Colors.green;
      case 'accepted':
      case 'delivered':
      case 'received':
        return Colors.orange;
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

class _DonorDetailsCard extends ConsumerWidget {
  final String donorId;
  const _DonorDetailsCard({required this.donorId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final donorAsync = ref.watch(userDetailsProvider(donorId));

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: donorAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(24.0),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) => const Padding(
          padding: EdgeInsets.all(16.0),
          child: Text('Failed to load Donor details'),
        ),
        data: (donor) {
          if (donor == null) {
            return const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text('Donor not found'),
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
                    child: donor.photoUrl != null
                        ? RemoteImageWidget(
                            imageUrl: donor.photoUrl!,
                            fit: BoxFit.cover,
                          )
                        : Container(
                            color: Theme.of(
                              context,
                            ).colorScheme.secondaryContainer,
                            child: Center(
                              child: Text(
                                donor.name.isEmpty
                                    ? '?'
                                    : donor.name[0].toUpperCase(),
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSecondaryContainer,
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
                        donor.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        donor.email,
                        style: const TextStyle(color: Colors.grey),
                      ),
                      if (donor.mobileNumber != null &&
                          donor.mobileNumber!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        InkWell(
                          onTap: () async {
                            final Uri telLaunchUri = Uri(
                              scheme: 'tel',
                              path: donor.mobileNumber,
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
                              Icon(
                                Icons.phone,
                                size: 14,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                donor.mobileNumber!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        'Donor Account',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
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

class _UrgencyBadge extends StatelessWidget {
  final String level;
  const _UrgencyBadge({required this.level});

  @override
  Widget build(BuildContext context) {
    Color color;
    String label;
    switch (level) {
      case 'high':
        color = Colors.red;
        label = 'High';
        break;
      case 'medium':
        color = Colors.orange;
        label = 'Med';
        break;
      default:
        color = Colors.blueGrey;
        label = 'Low';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
