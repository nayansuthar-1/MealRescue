/// **Presentation Layer – Dashboard Screen**
///
/// The main hub of the app after login.
/// Shows a different UI depending on the user's role (donor / ngo).
///
/// - Donors see: summary stats + navigation to their donations & create form.
/// - NGOs see: summary stats + navigation to nearby & accepted donations.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:meal_rescue/core/constants/app_constants.dart';
import 'package:meal_rescue/features/auth/presentation/providers/auth_providers.dart';
import 'package:meal_rescue/features/auth/presentation/screens/login_screen.dart';
import 'package:meal_rescue/features/donation/presentation/providers/donation_providers.dart';
import 'package:meal_rescue/features/donation/presentation/screens/create_donation_screen.dart';
import 'package:meal_rescue/features/donation/presentation/screens/donor_donations_screen.dart';
import 'package:meal_rescue/features/ngo/presentation/screens/accepted_donations_screen.dart';
import 'package:meal_rescue/features/ngo/presentation/screens/donation_map_screen.dart';
import 'package:meal_rescue/features/ngo/presentation/screens/nearby_donations_screen.dart';
import 'package:meal_rescue/features/ngo/presentation/screens/completed_donations_screen.dart';
import 'package:meal_rescue/features/profile/presentation/screens/profile_screen.dart';
import 'package:meal_rescue/features/profile/presentation/screens/notification_screen.dart';
import 'package:meal_rescue/core/widgets/remote_image_widget.dart';
import 'package:meal_rescue/services/notification_providers.dart';
import 'package:meal_rescue/features/dashboard/presentation/screens/impact_page.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);

    if (user == null) {
      // Not logged in — redirect
      return const LoginScreen();
    }

    final isDonor = user.role == AppConstants.roleDonor;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(isDonor ? 'Donor Dashboard' : 'NGO Dashboard'),
        actions: [
          // ── Notification Bell ──────────────────────────────────────
          Consumer(
            builder: (context, ref, child) {
              final unreadCountAsync = ref.watch(
                unreadNotificationsCountProvider,
              );
              return unreadCountAsync.when(
                data: (unreadCount) => Stack(
                  alignment: Alignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.notifications_outlined),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const NotificationScreen(),
                        ),
                      ),
                    ),
                    if (unreadCount > 0)
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          child: Text(
                            '$unreadCount',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                loading: () => IconButton(
                  icon: const Icon(Icons.notifications_outlined),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NotificationScreen(),
                    ),
                  ),
                ),
                error: (err, stack) {
                  debugPrint('Badge error: $err');
                  return IconButton(
                    icon: const Icon(
                      Icons.notifications_outlined,
                      color: Colors.orange,
                    ), // Indicator for error
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const NotificationScreen(),
                      ),
                    ),
                  );
                },
              );
            },
          ),
          // ── Profile Avatar ─────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              ),
              borderRadius: BorderRadius.circular(20),
              child: ClipOval(
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: user.photoUrl != null
                      ? RemoteImageWidget(
                          imageUrl: user.photoUrl!,
                          fit: BoxFit.cover,
                          enableFullScreen: false,
                        )
                      : Container(
                          color: colorScheme.primaryContainer,
                          child: Center(
                            child: Text(
                              (user.name[0]).toUpperCase(),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator.adaptive(
        onRefresh: () async {
          // Invalidate caches to force refresh
          ref.invalidate(allDonationsProvider);
          if (isDonor) {
            ref.invalidate(donorDonationsProvider);
          } else {
            ref.invalidate(openDonationsProvider);
            ref.invalidate(ngoDonationsProvider);
          }
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Welcome card ──────────────────────────────────────
              _WelcomeCard(
                name: user.name,
                role: user.role,
                colorScheme: colorScheme,
              ),
              const SizedBox(height: 20),

              // ── Pending Approval Banner (NGOs) ─────────────────────
              if (!isDonor && !user.isApproved)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber.shade300),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.hourglass_top,
                        color: Colors.amber.shade700,
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pending Admin Approval',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.amber.shade900,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Your NGO account is under review. You cannot accept donations until approved by an admin.',
                              style: TextStyle(
                                color: Colors.amber.shade800,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

              // ── Summary statistics ────────────────────────────────
              Text(
                'Summary',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              _StatsGrid(isDonor: isDonor, userId: user.id),
              const SizedBox(height: 28),

              // ── Quick actions ──────────────────────────────────────
              Text(
                'Quick Actions',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),

              if (isDonor) ...[
                _ActionCard(
                  icon: Icons.add_circle_outline,
                  title: 'Post New Donation',
                  subtitle: 'Share surplus food with nearby NGOs',
                  color: colorScheme.primary,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CreateDonationScreen(),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _ActionCard(
                  icon: Icons.list_alt,
                  title: 'My Donations',
                  subtitle: 'View and manage your posted donations',
                  color: colorScheme.secondary,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const DonorDonationsScreen(),
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 8),
                _ActionCard(
                  icon: Icons.map_outlined,
                  title: 'View on Map',
                  subtitle: 'See all donations on an interactive map',
                  color: Colors.teal,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const DonationMapScreen(),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 28),
            ],
          ),
        ),
      ),

      // ── FAB removed per user request ──────────────────
      floatingActionButton: null,
    );
  }
}

// ── Welcome Card ────────────────────────────────────────────────────────

class _WelcomeCard extends StatelessWidget {
  final String name;
  final String role;
  final ColorScheme colorScheme;

  const _WelcomeCard({
    required this.name,
    required this.role,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ImpactPage()),
      ),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [colorScheme.primary, colorScheme.primary.withAlpha(180)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Welcome back,',
              style: TextStyle(
                color: colorScheme.onPrimary.withAlpha(200),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              name,
              style: TextStyle(
                color: colorScheme.onPrimary,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: colorScheme.onPrimary.withAlpha(50),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                role == AppConstants.roleDonor ? 'Donor' : 'NGO',
                style: TextStyle(
                  color: colorScheme.onPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Stats Grid ──────────────────────────────────────────────────────────

class _StatsGrid extends ConsumerWidget {
  final bool isDonor;
  final String userId;

  const _StatsGrid({required this.isDonor, required this.userId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allDonationsAsync = ref.watch(allDonationsProvider);

    return allDonationsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Text('Error: $e'),
      data: (allDonations) {
        // Calculate stats based on role
        final myDonations = isDonor
            ? allDonations.where((d) => d.donorId == userId).toList()
            : allDonations.where((d) => d.acceptedBy == userId).toList();

        final totalPosted = isDonor
            ? myDonations.where((d) => d.status == 'open').length
            : allDonations.where((d) => d.status == 'open').length;
        final totalAccepted = isDonor
            ? myDonations
                  .where(
                    (d) =>
                        d.status == 'accepted' ||
                        d.status == 'delivered' ||
                        d.status == 'received',
                  )
                  .length
            : myDonations.where((d) => d.status != 'completed').length;
        final totalCompleted = isDonor
            ? myDonations
                  .where(
                    (d) =>
                        d.status == 'completed' ||
                        d.status == 'pending_approval',
                  )
                  .length
            : myDonations.where((d) => d.status == 'completed').length;

        return Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.volunteer_activism,
                value: '$totalPosted',
                label: isDonor ? 'Posted' : 'Available',
                color: Colors.green.shade600,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => isDonor
                        ? const DonorDonationsScreen(
                            filterStatus: 'open',
                            title: 'Posted Donations',
                          )
                        : const NearbyDonationsScreen(),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatCard(
                icon: Icons.handshake,
                value: '$totalAccepted',
                label: 'Accepted',
                color: Colors.orange.shade600,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => isDonor
                        ? const DonorDonationsScreen(
                            filterStatus: 'accepted',
                            title: 'Accepted Donations',
                          )
                        : const AcceptedDonationsScreen(),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _StatCard(
                label: isDonor ? 'Completed' : 'Completed',
                value: totalCompleted.toString(),
                icon: Icons.check_circle_outline,
                color: Colors.blue,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => isDonor
                        ? DonorDonationsScreen(
                            filterStatus: 'completed',
                            title: 'Completed with Proofs',
                          )
                        : const CompletedDonationsScreen(),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Individual stat card with icon, number, and label.
class _StatCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
        decoration: BoxDecoration(
          color: color.withAlpha(25),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withAlpha(80), width: 1.5),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withAlpha(40),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: color,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: color.withAlpha(200),
                fontWeight: FontWeight.w600,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Action Card ─────────────────────────────────────────────────────────

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: 'action-card-$title',
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withAlpha(25),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
