import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:math' as math;
import 'package:google_fonts/google_fonts.dart';
import 'package:meal_rescue/core/constants/app_constants.dart';
import 'package:meal_rescue/features/auth/presentation/providers/auth_providers.dart';
import 'package:meal_rescue/features/dashboard/presentation/providers/impact_providers.dart';
import 'package:meal_rescue/features/donation/presentation/screens/create_donation_screen.dart';
import 'package:meal_rescue/features/ngo/presentation/screens/nearby_donations_screen.dart';

class ImpactPage extends ConsumerStatefulWidget {
  const ImpactPage({super.key});

  @override
  ConsumerState<ImpactPage> createState() => _ImpactPageState();
}

class _ImpactPageState extends ConsumerState<ImpactPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  bool _showContent = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();

    // Slight delay for smooth entrance
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _showContent = true);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final statsAsync = ref.watch(impactStatsProvider);
    final isDonor = user?.role == AppConstants.roleDonor;
    final colorScheme = Theme.of(context).colorScheme;

    if (user == null) return const Scaffold();

    return Scaffold(
      body: Stack(
        children: [
          // ── Background Gradient ─────────────────────────────────────
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colorScheme.primary.withAlpha(20),
                  colorScheme.surface,
                ],
              ),
            ),
          ),

          CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 300,
                floating: false,
                pinned: true,
                backgroundColor: Colors.transparent,
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    children: [
                      _HeroAnimation(isDonor: isDonor, controller: _controller),
                    ],
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [
                      // ── Emotional Message ────────────────────────────────
                      AnimatedOpacity(
                        opacity: _showContent ? 1 : 0,
                        duration: const Duration(seconds: 1),
                        child: Column(
                          children: [
                            Text(
                              isDonor
                                  ? "Every meal you donate can change someone's day."
                                  : "Your work brings food and hope to communities.",
                              textAlign: TextAlign.center,
                              style: GoogleFonts.outfit(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: colorScheme.onSurface,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              isDonor
                                  ? "You are helping reduce food waste and feed people who need it."
                                  : "Together we are turning surplus food into meals.",
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),

                      // ── Personal Stats Section ───────────────────────────
                      statsAsync.when(
                        data: (stats) =>
                            _buildPersonalStats(stats, isDonor, colorScheme),
                        loading: () => const CircularProgressIndicator(),
                        error: (err, _) => const SizedBox(),
                      ),

                      const SizedBox(height: 32),

                      // ── Global Stats Section ────────────────────────────
                      statsAsync.when(
                        data: (stats) => _buildGlobalStats(stats, colorScheme),
                        loading: () => const SizedBox(),
                        error: (err, _) => const SizedBox(),
                      ),

                      const SizedBox(height: 48),

                      // ── Call to Action ──────────────────────────────────
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(
                              context,
                            ); // Go back to dashboard first
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => isDonor
                                    ? const CreateDonationScreen()
                                    : const NearbyDonationsScreen(),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade600,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 4,
                          ),
                          child: Text(
                            isDonor
                                ? "Donate Food Today"
                                : "Find Nearby Donations",
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPersonalStats(
    ImpactStats stats,
    bool isDonor,
    ColorScheme colorScheme,
  ) {
    return Column(
      children: [
        Row(
          children: [
            const Icon(Icons.auto_awesome, color: Colors.amber, size: 20),
            const SizedBox(width: 8),
            Text(
              "Your Impact 🌱",
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(10),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _StatItem(
                label: "Meals Saved",
                value: stats.userMeals.toString(),
                icon: Icons.restaurant,
                color: Colors.green,
              ),
              _StatItem(
                label: isDonor ? "Donations" : "Accepted",
                value: stats.userDonations.toString(),
                icon: Icons.favorite,
                color: Colors.redAccent,
              ),
              _StatItem(
                label: isDonor ? "NGOs Helped" : "Served",
                value: stats.userSecondaryMetric.toString(),
                icon: isDonor ? Icons.home_work : Icons.people,
                color: Colors.blue,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGlobalStats(ImpactStats stats, ColorScheme colorScheme) {
    return Column(
      children: [
        Row(
          children: [
            const Icon(Icons.public, color: Colors.blue, size: 20),
            const SizedBox(width: 8),
            Text(
              "MealRescue Community Impact",
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer.withAlpha(60),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colorScheme.primary.withAlpha(30)),
          ),
          child: Column(
            children: [
              _GlobalStatRow(
                label: "Meals Distributed",
                value: stats.globalMeals.toString(),
                icon: Icons.done_all,
              ),
              const Divider(height: 24),
              _GlobalStatRow(
                label: "Food Saved",
                value: "${stats.globalFoodSavedKg} kg",
                icon: Icons.eco,
              ),
              const Divider(height: 24),
              _GlobalStatRow(
                label: "Active NGOs",
                value: stats.globalActiveNgos.toString(),
                icon: Icons.handshake,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withAlpha(20),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ],
    );
  }
}

class _GlobalStatRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _GlobalStatRow({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Colors.blueGrey, size: 20),
        const SizedBox(width: 12),
        Text(
          label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
        const Spacer(),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.green.shade700,
          ),
        ),
      ],
    );
  }
}

class _HeroAnimation extends StatelessWidget {
  final bool isDonor;
  final AnimationController controller;

  const _HeroAnimation({required this.isDonor, required this.controller});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Stack(
      children: [
        // Center Main Icon
        Center(
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, child) {
              return Transform.scale(
                scale: 1.0 + (math.sin(controller.value * 2 * math.pi) * 0.05),
                child: Container(
                  padding: const EdgeInsets.all(30),
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withAlpha(30),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isDonor ? Icons.favorite_rounded : Icons.groups_rounded,
                    size: 80,
                    color: colorScheme.primary,
                  ),
                ),
              );
            },
          ),
        ),

        // Floating Elements
        ...List.generate(6, (index) {
          final icons = isDonor
              ? [Icons.favorite, Icons.restaurant, Icons.volunteer_activism]
              : [Icons.people, Icons.handshake, Icons.eco];

          return _FloatingIcon(
            icon: icons[index % icons.length],
            controller: controller,
            delay: index * 0.15,
            color: colorScheme.primary,
          );
        }),
      ],
    );
  }
}

class _FloatingIcon extends StatelessWidget {
  final IconData icon;
  final AnimationController controller;
  final double delay;
  final Color color;

  const _FloatingIcon({
    required this.icon,
    required this.controller,
    required this.delay,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        // Calculate progress with individual delay
        double progress = (controller.value + delay) % 1.0;

        // Random-ish properties based on delay to vary appearance
        double angle = (delay * 2 * math.pi) + (progress * 0.5);
        double distance = 60 + (progress * 100);
        double opacity = 1.0 - progress;
        double scale = 0.5 + (progress * 0.5);

        double x = math.cos(angle - math.pi / 2) * distance;
        double y = math.sin(angle - math.pi / 2) * distance;

        return Center(
          child: Transform.translate(
            offset: Offset(x, y - 20),
            child: Transform.scale(
              scale: scale,
              child: Opacity(
                opacity: opacity.clamp(0.0, 1.0),
                child: Icon(icon, color: color.withAlpha(150), size: 24),
              ),
            ),
          ),
        );
      },
    );
  }
}
