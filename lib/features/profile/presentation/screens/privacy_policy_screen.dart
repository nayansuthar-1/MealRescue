import 'package:flutter/material.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy Policy'), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your privacy is important to us. It is MealRescue\'s policy to respect your privacy regarding any information we may collect from you through our app.',
              style: TextStyle(fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 24),
            _buildSection(
              context,
              '1. Information We Collect',
              'We only ask for personal information when we truly need it to provide a service to you. We collect it by fair and lawful means, with your knowledge and consent.',
            ),
            _buildSection(
              context,
              '2. How We Use Information',
              'We use your information to facilitate food donations, verify NGO identity, and send important notifications related to your activity on the platform.',
            ),
            _buildSection(
              context,
              '3. Location Data',
              'MealRescue collects location data to show nearby food donations to NGOs. This data is only collected when you are actively using the app for these purposes.',
            ),
            _buildSection(
              context,
              '4. Data Retention',
              'We only retain collected information for as long as necessary to provide you with your requested service.',
            ),
            _buildSection(
              context,
              '5. Data Security',
              'What data we store, we’ll protect within commercially acceptable means to prevent loss and theft, as well as unauthorized access, disclosure, copying, use or modification.',
            ),
            const SizedBox(height: 40),
            const Center(
              child: Text(
                'MealRescue © 2024',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(BuildContext context, String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF4B5563),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
