/// **Presentation Layer – Donor Donations List (Phase 5)**
///
/// Refactored to show a compact list of donations.
/// Tapping an item navigates to [DonorDonationDetailsScreen].
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:meal_rescue/core/utils/helpers.dart';
import 'package:meal_rescue/features/auth/presentation/providers/auth_providers.dart';
import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';
import 'package:meal_rescue/features/donation/presentation/providers/donation_providers.dart';
import 'package:meal_rescue/features/donation/presentation/screens/donor_donation_details_screen.dart';
import 'package:meal_rescue/core/widgets/remote_image_widget.dart';

class DonorDonationsScreen extends ConsumerWidget {
  final String? filterStatus;
  final String title;

  const DonorDonationsScreen({
    super.key,
    this.filterStatus,
    this.title = 'My Donations',
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const Center(child: Text('Not logged in'));
    }

    final donationsAsync = ref.watch(donorDonationsProvider(user.id));

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: RefreshIndicator.adaptive(
        onRefresh: () async {
          ref.invalidate(donorDonationsProvider(user.id));
        },
        child: donationsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (donations) {
            final filtered = filterStatus == null
                ? donations
                : donations.where((d) {
                    if (filterStatus == 'accepted') {
                      return d.status == 'accepted' || 
                             d.status == 'delivered' || 
                             d.status == 'received';
                    }
                    if (filterStatus == 'completed') {
                      return d.status == 'completed' || 
                             d.status == 'pending_approval';
                    }
                    return d.status == filterStatus;
                  }).toList();

            if (filtered.isEmpty) {
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.inbox_outlined, size: 64, color: Colors.blueGrey),
                    SizedBox(height: 12),
                    Text(
                      'No donations yet.\nTap + to create your first one!',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.blueGrey),
                    ),
                  ],
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              itemCount: filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                return _DonationListTile(donation: filtered[index]);
              },
            );
          },
        ),
      ),
    );
  }
}

/// A compact tile showing a single donation summary.
class _DonationListTile extends ConsumerWidget {
  final DonationEntity donation;
  const _DonationListTile({required this.donation});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => DonorDonationDetailsScreen(donation: donation),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // ── Category Icon or Food Photo ──────────────────────────────
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: donation.foodImageUrl != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: RemoteImageWidget(
                          imageUrl: donation.foodImageUrl!,
                          fit: BoxFit.cover,
                        ),
                      )
                    : Icon(
                        Icons.food_bank_outlined,
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                        size: 28,
                      ),
              ),
              const SizedBox(width: 16),
              
              // ── Title & Date ────────────────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Hero(
                      tag: 'food-title-detail-${donation.id}', // Need to match details screen optionally
                      child: Material(
                        color: Colors.transparent,
                        child: Text(
                          donation.foodType,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      Helpers.formatDateTime(donation.pickupTime),
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                    ),
                  ],
                ),
              ),
              
              // ── Status Badge & Arrow ─────────────────────
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _statusColor(donation.status).withAlpha(30),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      Helpers.statusLabel(donation.status),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _statusColor(donation.status),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Icon(Icons.chevron_right, color: Colors.grey, size: 20),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'open':
        return Colors.green;
      case 'accepted':
        return Colors.orange;
      case 'completed':
        return Colors.blue;
      default:
        return Colors.blueGrey;
    }
  }
}

