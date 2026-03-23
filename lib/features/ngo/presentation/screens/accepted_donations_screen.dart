/// **Presentation Layer – NGO: Accepted Donations Screen (Phase 5)**
///
/// Shows all donations that this NGO has accepted.
/// Displays donor info, food category, urgency, and completion status.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:meal_rescue/core/utils/helpers.dart';
import 'package:meal_rescue/features/auth/presentation/providers/auth_providers.dart';
import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';
import 'package:meal_rescue/features/donation/presentation/providers/donation_providers.dart';
import 'package:meal_rescue/core/widgets/remote_image_widget.dart';
import 'package:meal_rescue/features/ngo/presentation/screens/ngo_donation_details_screen.dart';

class AcceptedDonationsScreen extends ConsumerWidget {
  const AcceptedDonationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const Center(child: Text('Not logged in'));
    }

    final donationsAsync = ref.watch(ngoDonationsProvider(user.id));

    return Scaffold(
      appBar: AppBar(title: const Text('Accepted Donations')),
      body: RefreshIndicator.adaptive(
        onRefresh: () async {
          ref.invalidate(ngoDonationsProvider(user.id));
        },
        child: donationsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (donations) {
            final active = donations
                .where((d) => d.status != 'completed')
                .toList();

            if (active.isEmpty) {
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.inbox_outlined,
                      size: 64,
                      color: Colors.blueGrey,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No active donations.\nBrowse nearby donations to get started!',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.blueGrey),
                    ),
                  ],
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: active.length,
              itemBuilder: (context, index) {
                return _AcceptedCard(donation: active[index]);
              },
            );
          },
        ),
      ),
    );
  }
}

// ── Accepted Card ───────────────────────────────────────────────────────

class _AcceptedCard extends StatelessWidget {
  final DonationEntity donation;
  const _AcceptedCard({required this.donation});

  @override
  Widget build(BuildContext context) {
    final isCompleted = donation.status == 'completed';
    final isPendingApproval = donation.status == 'pending_approval';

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
              builder: (_) => NgoDonationDetailsScreen(donation: donation),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // ── Category Icon or Food Photo ──────────────────────────
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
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
                        Icons.volunteer_activism_outlined,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSecondaryContainer,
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
                      tag: 'food-title-detail-${donation.id}',
                      child: Material(
                        color: Colors.transparent,
                        child: Text(
                          donation.foodType,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      Helpers.formatDateTime(donation.pickupTime),
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

              // ── Status Badge & Arrow ─────────────────────
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isCompleted
                          ? Colors.green.shade50
                          : (isPendingApproval
                                ? Colors.amber.shade50
                                : Colors.orange.shade50),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isCompleted
                              ? Icons.check_circle
                              : (isPendingApproval
                                    ? Icons.hourglass_top
                                    : Icons.pending_actions),
                          color: isCompleted
                              ? Colors.green
                              : (isPendingApproval
                                    ? Colors.amber.shade800
                                    : Colors.orange),
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isCompleted
                              ? 'Completed'
                              : (isPendingApproval ? 'Pending' : 'In Progress'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: isCompleted
                                ? Colors.green
                                : (isPendingApproval
                                      ? Colors.amber.shade800
                                      : Colors.orange),
                          ),
                        ),
                      ],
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
}
