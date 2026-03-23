/// **Presentation Layer – Donation Map Screen (Phase 3)**
///
/// OpenStreetMap showing all donations as colored markers.
/// - Green = open
/// - Orange = accepted
///
/// Tap a marker → bottom sheet with donation info + accept action.
/// Auto-zooms to current location when GPS becomes available.
library;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import 'package:meal_rescue/core/utils/helpers.dart';
import 'package:meal_rescue/features/auth/presentation/providers/auth_providers.dart';
import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';
import 'package:meal_rescue/features/donation/presentation/providers/donation_providers.dart';
import 'package:meal_rescue/services/location_providers.dart';
import 'package:meal_rescue/services/user_lookup_provider.dart';
import 'package:meal_rescue/core/widgets/remote_image_widget.dart';
import 'package:url_launcher/url_launcher.dart';

class DonationMapScreen extends ConsumerStatefulWidget {
  const DonationMapScreen({super.key});

  @override
  ConsumerState<DonationMapScreen> createState() => _DonationMapScreenState();
}

class _DonationMapScreenState extends ConsumerState<DonationMapScreen> {
  final MapController _mapController = MapController();
  bool _hasCentered = false;
  bool _isSatelliteMode = false;

  @override
  Widget build(BuildContext context) {
    final donationsAsync = ref.watch(allDonationsProvider);
    final locationAsync = ref.watch(currentLocationProvider);
    final user = ref.watch(currentUserProvider);

    // Once location is available, auto-center the map
    final position = locationAsync.valueOrNull;
    if (position != null && !_hasCentered) {
      // Schedule the move after the current frame to avoid build errors
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _mapController.move(
            LatLng(position.latitude, position.longitude),
            14,
          );
          _hasCentered = true;
        }
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Donation Map'),
        actions: [
          // Re-center on my location
          IconButton(
            icon: const Icon(Icons.my_location),
            tooltip: 'My Location',
            onPressed: () {
              final pos = locationAsync.valueOrNull;
              if (pos != null) {
                _mapController.move(LatLng(pos.latitude, pos.longitude), 14);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('📍 Location not available yet'),
                  ),
                );
              }
            },
          ),
          // Toggle Map Mode (Satellite)
          IconButton(
            icon: Icon(
              _isSatelliteMode
                  ? Icons.map_outlined
                  : Icons.satellite_alt_outlined,
            ),
            tooltip: _isSatelliteMode ? 'Standard Map' : 'Satellite Map',
            onPressed: () =>
                setState(() => _isSatelliteMode = !_isSatelliteMode),
          ),
          // Legend info
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'Map Legend',
            onPressed: () => _showLegend(context),
          ),
        ],
      ),
      body: donationsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (donations) {
          // Show ALL donations — with fallback location for those without GPS
          final defaultCenter = position != null
              ? LatLng(position.latitude, position.longitude)
              : donations.isNotEmpty && donations.first.hasCoordinates
              ? LatLng(donations.first.latitude!, donations.first.longitude!)
              : const LatLng(20.5937, 78.9629); // India center

          // Auto-center on donations if no GPS but has donations
          if (!_hasCentered && position == null && donations.isNotEmpty) {
            final firstWithCoords = donations
                .where((d) => d.hasCoordinates)
                .firstOrNull;
            if (firstWithCoords != null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _mapController.move(
                    LatLng(
                      firstWithCoords.latitude!,
                      firstWithCoords.longitude!,
                    ),
                    13,
                  );
                  _hasCentered = true;
                }
              });
            }
          }

          return FlutterMap(
            mapController: _mapController,
            options: MapOptions(initialCenter: defaultCenter, initialZoom: 13),
            children: [
              if (_isSatelliteMode)
                // Google Satellite tiles
                TileLayer(
                  urlTemplate:
                      'https://mt1.google.com/vt/lyrs=s&x={x}&y={y}&z={z}',
                  userAgentPackageName: 'com.meal_rescue.meal_rescue',
                )
              else
                // Google Roadmap tiles
                TileLayer(
                  urlTemplate:
                      'https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}',
                  userAgentPackageName: 'com.meal_rescue.meal_rescue',
                ),

              // Markers
              MarkerLayer(
                markers: [
                  // ── User's current location (pulsing blue dot) ─────
                  if (position != null)
                    Marker(
                      point: LatLng(position.latitude, position.longitude),
                      width: 30,
                      height: 30,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.blue.withAlpha(200),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.blue.withAlpha(100),
                              blurRadius: 12,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.person,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),

                  // ── Donation markers ───────────────────────────────
                  ...donations
                      .where((d) => d.hasCoordinates && d.shouldShowInDiscovery)
                      .map((donation) {
                        final isOpen = donation.status == 'open';
                        final isCompleted = donation.status == 'completed';
                        final markerColor = isCompleted
                            ? Colors.blue.shade600
                            : isOpen
                            ? Colors.green.shade600
                            : Colors.orange.shade600;
                        final markerIcon = isCompleted
                            ? Icons.check_circle
                            : isOpen
                            ? Icons.restaurant
                            : Icons.handshake;
                        return Marker(
                          point: LatLng(
                            donation.latitude!,
                            donation.longitude!,
                          ),
                          width: 44,
                          height: 44,
                          child: GestureDetector(
                            onTap: () => _showDonationSheet(
                              context,
                              ref,
                              donation,
                              user?.id ?? '',
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                color: markerColor,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: markerColor.withAlpha(100),
                                    blurRadius: 6,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                              child: Icon(
                                markerIcon,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        );
                      }),
                ],
              ),
            ],
          );
        },
      ),

      // ── Loading overlay when waiting for location ──────────────────
      floatingActionButton: locationAsync is AsyncLoading
          ? FloatingActionButton.small(
              backgroundColor: Colors.white,
              onPressed: null,
              child: const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : null,
    );
  }

  /// Show a bottom sheet with donation details + accept action.
  void _showDonationSheet(
    BuildContext context,
    WidgetRef ref,
    DonationEntity donation,
    String ngoId,
  ) {
    final isOpen = donation.status == 'open';

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        // Wrap in Consumer so Riverpod ref works inside the modal
        return Consumer(
          builder: (consumerCtx, consumerRef, _) {
            final donorNameAsync = consumerRef.watch(
              userNameProvider(donation.donorId),
            );
            final ngoNameAsync =
                donation.acceptedBy != null && donation.acceptedBy!.isNotEmpty
                ? consumerRef.watch(userNameProvider(donation.acceptedBy!))
                : null;

            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle bar
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.blueGrey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Title + status + urgency
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          donation.foodType,
                          style: Theme.of(consumerCtx).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      // Urgency badge
                      _urgencyBadge(donation.urgencyLevel),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isOpen
                              ? Colors.green.shade100
                              : Colors.orange.shade100,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          isOpen ? 'Open' : 'Accepted',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isOpen ? Colors.green : Colors.orange,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ── Food Image ───────────────────────────────────
                  if (donation.foodImageUrl != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: RemoteImageWidget(
                        imageUrl: donation.foodImageUrl!,
                        height: 140,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Donor info
                  donorNameAsync.when(
                    data: (name) =>
                        _SheetRow(Icons.person_outline, 'Donor: $name'),
                    loading: () =>
                        _SheetRow(Icons.person_outline, 'Donor: Loading…'),
                    error: (_, _) =>
                        _SheetRow(Icons.person_outline, 'Donor: Unknown'),
                  ),

                  // NGO info (if accepted)
                  if (ngoNameAsync != null)
                    ngoNameAsync.when(
                      data: (name) => _SheetRow(
                        Icons.business_outlined,
                        'Accepted by: $name',
                      ),
                      loading: () => _SheetRow(
                        Icons.business_outlined,
                        'Accepted by: Loading…',
                      ),
                      error: (_, _) => _SheetRow(
                        Icons.business_outlined,
                        'Accepted by: Unknown',
                      ),
                    ),

                  // Food category
                  _SheetRow(
                    Icons.category_outlined,
                    'Category: ${_categoryLabel(donation.foodCategory)}',
                  ),

                  // Details
                  _SheetRow(
                    Icons.production_quantity_limits,
                    donation.quantity,
                  ),
                  _SheetRow(
                    Icons.schedule,
                    Helpers.formatDateTime(donation.pickupTime),
                  ),
                  _SheetRow(Icons.location_on_outlined, donation.location),

                  // Expiry info
                  if (donation.expiresAt != null)
                    _SheetRow(
                      Icons.timer_outlined,
                      'Expires: ${Helpers.formatDateTime(donation.expiresAt!)}',
                    ),

                  const SizedBox(height: 16),

                  // Navigate button (Always show if coordinates exist)
                  if (donation.hasCoordinates)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final url = Uri.parse(
                              'google.navigation:q=${donation.latitude},${donation.longitude}',
                            );
                            final fallbackUrl = Uri.parse(
                              'https://www.google.com/maps/search/?api=1&query=${donation.latitude},${donation.longitude}',
                            );
                            if (await canLaunchUrl(url)) {
                              await launchUrl(url);
                            } else {
                              await launchUrl(
                                fallbackUrl,
                                mode: LaunchMode.externalApplication,
                              );
                            }
                          },
                          icon: const Icon(
                            Icons.navigation_outlined,
                            color: Colors.blue,
                          ),
                          label: const Text('Navigate in Google Maps'),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: Colors.blue.shade200),
                            foregroundColor: Colors.blue.shade700,
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(height: 12),

                  // Accept button (only for open donations)
                  if (isOpen)
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final currentUser = consumerRef.read(
                            currentUserProvider,
                          );

                          // Block suspended users
                          if (currentUser?.isSuspended == true) {
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    '🚫 Your account is suspended.',
                                  ),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                            return;
                          }

                          // Block unapproved NGOs
                          if (currentUser?.isApproved == false) {
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    '⏳ Your NGO is pending admin approval.',
                                  ),
                                  backgroundColor: Colors.amber,
                                ),
                              );
                            }
                            return;
                          }

                          try {
                            final success = await consumerRef
                                .read(acceptDonationProvider.notifier)
                                .accept(donation.id, ngoId);

                            if (ctx.mounted) Navigator.pop(ctx);

                            if (success && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('🤝 Donation accepted!'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          } catch (e) {
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Error: $e'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.handshake_outlined),
                        label: const Text('Accept Donation'),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Category label helper.
  String _categoryLabel(String cat) {
    switch (cat) {
      case 'veg':
        return '🥬 Veg';
      case 'non-veg':
        return '🍗 Non-Veg';
      case 'packaged':
        return '📦 Packaged';
      case 'cooked':
        return '🍲 Cooked';
      default:
        return cat;
    }
  }

  /// Urgency badge widget.
  Widget _urgencyBadge(String level) {
    Color color;
    String label;
    switch (level) {
      case 'high':
        color = Colors.red;
        label = '🚨 High';
        break;
      case 'medium':
        color = Colors.orange;
        label = '⏰ Med';
        break;
      default:
        color = Colors.blueGrey;
        label = '📋 Low';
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
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  /// Map legend dialog.
  void _showLegend(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Map Legend'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.circle, color: Colors.green, size: 22),
                SizedBox(width: 10),
                Text('Open Donation'),
              ],
            ),
            SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.circle, color: Colors.orange, size: 22),
                SizedBox(width: 10),
                Text('Accepted Donation'),
              ],
            ),
            SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.circle, color: Colors.blue, size: 22),
                SizedBox(width: 10),
                Text('Your Location'),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

/// Helper row for the bottom sheet.
class _SheetRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _SheetRow(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.blueGrey),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );
  }
}
