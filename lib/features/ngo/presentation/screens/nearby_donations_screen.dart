/// **Presentation Layer – NGO: Nearby Donations Screen (Phase 5)**
///
/// Lists open donations with real GPS-based distance.
/// Shows donor info, food category, urgency badge, and AI match score.
/// Features: distance filter chips (5/10/20 km), "View on Map" button.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:meal_rescue/features/auth/presentation/providers/auth_providers.dart';
import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';
import 'package:meal_rescue/features/donation/presentation/providers/donation_providers.dart';
import 'package:meal_rescue/features/ngo/presentation/screens/donation_map_screen.dart';
import 'package:meal_rescue/services/location_providers.dart';
import 'package:meal_rescue/features/ngo/presentation/screens/ngo_donation_details_screen.dart';

class NearbyDonationsScreen extends ConsumerStatefulWidget {
  const NearbyDonationsScreen({super.key});

  @override
  ConsumerState<NearbyDonationsScreen> createState() =>
      _NearbyDonationsScreenState();
}

class _NearbyDonationsScreenState extends ConsumerState<NearbyDonationsScreen> {
  /// Currently selected distance filter in km (null = show all).
  double? _filterKm;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final donationsAsync = ref.watch(openDonationsProvider);
    final locationAsync = ref.watch(currentLocationProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nearby Donations'),
        actions: [
          IconButton(
            icon: const Icon(Icons.map_outlined),
            tooltip: 'View on Map',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DonationMapScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Distance filter chips ──────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.filter_alt_outlined, size: 18),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'All',
                  selected: _filterKm == null,
                  onTap: () => setState(() => _filterKm = null),
                ),
                const SizedBox(width: 6),
                _FilterChip(
                  label: '5 km',
                  selected: _filterKm == 5,
                  onTap: () => setState(() => _filterKm = 5),
                ),
                const SizedBox(width: 6),
                _FilterChip(
                  label: '10 km',
                  selected: _filterKm == 10,
                  onTap: () => setState(() => _filterKm = 10),
                ),
                const SizedBox(width: 6),
                _FilterChip(
                  label: '20 km',
                  selected: _filterKm == 20,
                  onTap: () => setState(() => _filterKm = 20),
                ),
              ],
            ),
          ),

          // ── Donation list ──────────────────────────────────────
          Expanded(
            child: RefreshIndicator.adaptive(
              onRefresh: () async {
                ref.invalidate(openDonationsProvider);
                ref.invalidate(currentLocationProvider);
              },
              child: donationsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (donations) {
                  if (donations.isEmpty) {
                    return const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.search_off,
                            size: 64,
                            color: Colors.blueGrey,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'No open donations right now.',
                            style: TextStyle(color: Colors.blueGrey),
                          ),
                        ],
                      ),
                    );
                  }

                  final position = locationAsync.valueOrNull;

                  final withDistance = donations.map((d) {
                    double? dist;
                    if (position != null && d.hasCoordinates) {
                      final service = ref.read(locationServiceProvider);
                      dist = service.distanceInKm(
                        fromLat: position.latitude,
                        fromLng: position.longitude,
                        toLat: d.latitude!,
                        toLng: d.longitude!,
                      );
                    }
                    return (donation: d, distance: dist);
                  }).toList();

                  final filtered = _filterKm == null
                      ? withDistance
                      : withDistance
                            .where(
                              (item) =>
                                  item.distance != null &&
                                  item.distance! <= _filterKm!,
                            )
                            .toList();

                  filtered.sort((a, b) {
                    if (a.distance == null && b.distance == null) return 0;
                    if (a.distance == null) return 1;
                    if (b.distance == null) return -1;
                    return a.distance!.compareTo(b.distance!);
                  });

                  if (filtered.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.location_off,
                            size: 64,
                            color: Colors.orange,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No donations within ${_filterKm!.toInt()} km.',
                            style: const TextStyle(color: Colors.orange),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _filterKm = null),
                            child: const Text('Show all'),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return _OpenDonationCard(
                        donation: item.donation,
                        distance: item.distance,
                        ngoId: user?.id ?? '',
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Filter Chip ─────────────────────────────────────────────────────────

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? colorScheme.primary
              : colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected
                ? colorScheme.onPrimary
                : colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

// ── Donation Card ───────────────────────────────────────────────────────

class _OpenDonationCard extends ConsumerWidget {
  final DonationEntity donation;
  final double? distance;
  final String ngoId;

  const _OpenDonationCard({
    required this.donation,
    required this.distance,
    required this.ngoId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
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
              builder: (_) => NgoDonationDetailsScreen(
                donation: donation,
                distance: distance,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // ── Category Icon & Urgency ──────────────────────────────
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: donation.isExpired
                          ? Colors.grey.shade100
                          : colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.fastfood_outlined,
                      color: donation.isExpired
                          ? Colors.grey.shade400
                          : colorScheme.onPrimaryContainer,
                      size: 28,
                    ),
                  ),
                  if (donation.urgencyLevel == 'high')
                    Positioned(
                      top: -4,
                      right: -4,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.warning,
                          size: 10,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 16),

              // ── Title & Distance ────────────────────────────────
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
                      distance != null
                          ? '${distance!.toStringAsFixed(1)} km away'
                          : 'Location unknown',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

              // ── Badges & Arrow ─────────────────────
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (donation.isExpired)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      margin: const EdgeInsets.only(bottom: 4),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Colors.grey.shade400),
                      ),
                      child: Text(
                        'EXPIRED',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                  _UrgencyBadge(level: donation.urgencyLevel),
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

/// Urgency badge widget.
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
