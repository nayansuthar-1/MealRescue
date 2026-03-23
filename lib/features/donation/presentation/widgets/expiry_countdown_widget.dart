import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meal_rescue/features/donation/domain/entities/donation_entity.dart';
import 'package:meal_rescue/features/donation/presentation/providers/donation_providers.dart';

class ExpiryCountdownWidget extends ConsumerStatefulWidget {
  final DonationEntity donation;

  const ExpiryCountdownWidget({super.key, required this.donation});

  @override
  ConsumerState<ExpiryCountdownWidget> createState() =>
      _ExpiryCountdownWidgetState();
}

class _ExpiryCountdownWidgetState extends ConsumerState<ExpiryCountdownWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _hasTriggeredExpiry = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _triggerExpiry() {
    if (_hasTriggeredExpiry) return;
    _hasTriggeredExpiry = true;

    // Defer the provider call until after build phase
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(expireDonationProvider.notifier).expire(widget.donation.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // If it's already expired or completed, don't show the active countdown
    if (widget.donation.status == 'completed') return const SizedBox.shrink();
    if (widget.donation.status == 'expired' || widget.donation.isExpired) {
      if (!_hasTriggeredExpiry && widget.donation.status != 'expired') {
        _triggerExpiry();
      }
      return _buildExpiredState(context);
    }

    if (widget.donation.expiresAt == null) return const SizedBox.shrink();

    final countdownAsync = ref.watch(
      expiryCountdownProvider(widget.donation.expiresAt!),
    );

    return countdownAsync.when(
      data: (remaining) {
        if (remaining.inSeconds <= 0) {
          _triggerExpiry();
          return _buildExpiredState(context);
        }

        return _buildActiveCountdown(context, remaining);
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  Widget _buildActiveCountdown(BuildContext context, Duration remaining) {
    final hours = remaining.inHours;
    final minutes = remaining.inMinutes.remainder(60);
    final seconds = remaining.inSeconds.remainder(60);

    // Dynamic coloring based on urgency
    Color primaryColor = Colors.green;
    Color secondaryColor = Colors.green.shade700;
    Color bgColor = Colors.green.shade50;
    bool isUrgent = false;

    if (remaining.inMinutes < 20) {
      primaryColor = Colors.redAccent;
      secondaryColor = Colors.red;
      bgColor = Colors.red.shade50;
      isUrgent = true;
    } else if (remaining.inHours < 1) {
      primaryColor = Colors.orange;
      secondaryColor = Colors.deepOrange;
      bgColor = Colors.orange.shade50;
    }

    // Time calculation for progress circle
    final maxDuration = widget.donation.expiresAt!.difference(
      widget.donation.pickupTime,
    );
    double progress = 1.0;
    if (maxDuration.inSeconds > 0) {
      progress = remaining.inSeconds / maxDuration.inSeconds;
    }

    Widget content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [bgColor, bgColor.withAlpha(150)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: primaryColor.withAlpha(50), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withAlpha(15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 56,
            height: 56,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 6,
                  strokeCap: StrokeCap.round,
                  valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                  backgroundColor: primaryColor.withAlpha(40),
                ),
                Center(
                  child: Icon(
                    isUrgent ? Icons.warning_rounded : Icons.timer_rounded,
                    color: primaryColor,
                    size: 26,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isUrgent ? 'Expiring Soon' : 'Time Remaining',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: secondaryColor,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    _buildTimeBlock(
                      hours.toString().padLeft(2, '0'),
                      'h',
                      primaryColor,
                    ),
                    _buildColon(primaryColor),
                    _buildTimeBlock(
                      minutes.toString().padLeft(2, '0'),
                      'm',
                      primaryColor,
                    ),
                    _buildColon(primaryColor),
                    _buildTimeBlock(
                      seconds.toString().padLeft(2, '0'),
                      's',
                      primaryColor,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (isUrgent) {
      return ScaleTransition(scale: _pulseAnimation, child: content);
    }
    return content;
  }

  Widget _buildTimeBlock(String value, String label, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 26,
            fontFamily: 'monospace',
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: color.withAlpha(180),
          ),
        ),
      ],
    );
  }

  Widget _buildColon(Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        ':',
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: color.withAlpha(150),
        ),
      ),
    );
  }

  Widget _buildExpiredState(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Column(
        children: [
          const Icon(Icons.block, color: Colors.red, size: 48),
          const SizedBox(height: 12),
          const Text(
            'Donation Expired',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: Colors.red,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'This food donation has passed its safe consumption window.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.red.shade900),
          ),
        ],
      ),
    );
  }
}
