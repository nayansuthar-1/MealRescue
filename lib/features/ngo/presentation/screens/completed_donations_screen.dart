/// **Presentation Layer – NGO: Completed Donations Screen**
///
/// Shows all donations that this NGO has successfully completed and admin approved.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:meal_rescue/core/utils/helpers.dart';
import 'package:meal_rescue/features/auth/presentation/providers/auth_providers.dart';
import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';
import 'package:meal_rescue/features/donation/presentation/providers/donation_providers.dart';
import 'package:meal_rescue/core/widgets/remote_image_widget.dart';
import 'package:meal_rescue/features/ngo/presentation/screens/ngo_donation_details_screen.dart';

class CompletedDonationsScreen extends ConsumerWidget {
  const CompletedDonationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const Center(child: Text('Not logged in'));
    }

    final donationsAsync = ref.watch(ngoDonationsProvider(user.id));

    return Scaffold(
      appBar: AppBar(title: const Text('Donation History')),
      body: RefreshIndicator.adaptive(
        onRefresh: () async {
          ref.invalidate(ngoDonationsProvider(user.id));
        },
        child: donationsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (donations) {
            final completed = donations
                .where((d) => d.status == 'completed')
                .toList();

            if (completed.isEmpty) {
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.history, size: 64, color: Colors.blueGrey),
                    SizedBox(height: 12),
                    Text(
                      'No completed donations yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.blueGrey),
                    ),
                  ],
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: completed.length,
              itemBuilder: (context, index) {
                return _CompletedCard(donation: completed[index]);
              },
            );
          },
        ),
      ),
    );
  }
}

class _CompletedCard extends StatelessWidget {
  final DonationEntity donation;
  const _CompletedCard({required this.donation});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
              // ── Image or Icon ──────────────────────────────
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: donation.foodImageUrl != null
                    ? RemoteImageWidget(
                        imageUrl: donation.foodImageUrl!,
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        width: 60,
                        height: 60,
                        color: Theme.of(context).colorScheme.secondaryContainer,
                        child: Icon(
                          Icons.restaurant,
                          color: Theme.of(context).colorScheme.onSecondaryContainer,
                        ),
                      ),
              ),
              const SizedBox(width: 16),

              // ── Title & Date ────────────────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      donation.foodType,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Completed on ${Helpers.formatDateTime(donation.completedAt ?? donation.pickupTime)}',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                    ),
                  ],
                ),
              ),

              // ── Success Icon ──────────────────────────────
              const Icon(Icons.verified, color: Colors.green, size: 24),
            ],
          ),
        ),
      ),
    );
  }
}
