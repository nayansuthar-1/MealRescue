import 'package:flutter/material.dart';

class TermsConditionsScreen extends StatelessWidget {
  const TermsConditionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Terms & Conditions'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSection(
              context,
              'General Information',
              'MealRescue is a platform connecting food donors and NGOs to reduce food waste and help those in need.',
            ),
            _buildSection(
              context,
              'NGO Verification',
              'NGOs must undergo a thorough verification process by our admin team before they are allowed to accept donations on the platform. This ensures the credibility and safety of our community.',
            ),
            _buildSection(
              context,
              'Platform Responsibility',
              'MealRescue acts as a facilitator. The platform is not responsible for food quality, delivery logistics, or the conduct of individual donors or NGOs. Users are encouraged to verify details independently during handover.',
            ),
            _buildSection(
              context,
              'Voluntary Contributions',
              'Optional contributions made through the platform are used solely to support platform development, server maintenance, and operational costs. These are not payments for food or services.',
            ),
            _buildSection(
              context,
              'User Conduct',
              'All users are expected to maintain professional and ethical standards. Any misuse of the platform, including fraudulent activities or safety violations, may result in permanent suspension.',
            ),
            const SizedBox(height: 40),
            Center(
              child: Text(
                'Last Updated: March 2024',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(BuildContext context, String title, String content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: Color(0xFF4B5563),
            ),
          ),
        ],
      ),
    );
  }
}
