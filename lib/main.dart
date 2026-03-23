/// **MealRescue – Application Entry Point**
///
/// This is the root of the Flutter application.
/// It wraps the widget tree in a [ProviderScope] (required by Riverpod)
/// and checks for an existing session on startup.
///
/// Phase 4: Initializes FCM notifications on startup.
library;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:meal_rescue/firebase_options.dart';

import 'package:meal_rescue/core/constants/app_constants.dart';
import 'package:meal_rescue/core/theme/app_theme.dart';
import 'package:meal_rescue/features/auth/presentation/providers/auth_providers.dart';
import 'package:meal_rescue/features/auth/presentation/screens/login_screen.dart';
import 'package:meal_rescue/features/dashboard/presentation/screens/dashboard_screen.dart';

import 'package:meal_rescue/services/notification_service.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase before anything else.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Initialize notification service (Phase 4)
  final notificationService = NotificationService();
  await notificationService.initialize();

  runApp(
    /// [ProviderScope] is the root of all Riverpod providers.
    const ProviderScope(child: MealRescueApp()),
  );
}

/// Root widget that configures theming and determines the initial screen.
class MealRescueApp extends ConsumerStatefulWidget {
  const MealRescueApp({super.key});

  @override
  ConsumerState<MealRescueApp> createState() => _MealRescueAppState();
}

class _MealRescueAppState extends ConsumerState<MealRescueApp> {
  /// Whether the app is still checking for an existing session.
  bool _isCheckingSession = true;

  @override
  void initState() {
    super.initState();
    _setHighRefreshRate();
    _checkSession();
  }

  Future<void> _setHighRefreshRate() async {
    try {
      await FlutterDisplayMode.setHighRefreshRate();
    } catch (e) {
      // Ignored
    }
  }

  /// Restore a persisted session (if any) from SharedPreferences.
  Future<void> _checkSession() async {
    await ref.read(currentUserProvider.notifier).restoreSession();
    if (mounted) {
      setState(() => _isCheckingSession = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);

    return MaterialApp(
      navigatorKey: navigatorKey,
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      themeMode: ThemeMode.light,

      // Show a splash while checking session, then route accordingly
      home: _isCheckingSession
          ? const _SplashScreen()
          : user != null
          ? const DashboardScreen()
          : const LoginScreen(),
    );
  }
}

/// A simple branded splash screen shown while the session is restored.
class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.restaurant_rounded,
              size: 80,
              color: colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              AppConstants.appName,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppConstants.tagline,
              style: TextStyle(
                fontSize: 14,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 32),
            CircularProgressIndicator(color: colorScheme.primary),
          ],
        ),
      ),
    );
  }
}
