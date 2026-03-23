/// **Services Layer – Dependency Injection via Riverpod**
///
/// This file wires up all repository providers.
/// UI widgets read from these providers instead of creating
/// repositories directly.
///
/// ── Phase 2: Firebase implementations are now the default ──
/// Mock repositories are kept in the codebase for offline testing.
/// To switch back to mock, just swap the return values below.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:meal_rescue/features/auth/data/repositories/firebase_auth_repository.dart';
import 'package:meal_rescue/features/auth/domain/repositories/auth_repository.dart';
import 'package:meal_rescue/features/donation/data/repositories/firebase_donation_repository.dart';
import 'package:meal_rescue/features/donation/domain/repositories/donation_repository.dart';
import 'package:meal_rescue/features/report/data/repositories/firebase_report_repository.dart';
import 'package:meal_rescue/features/report/domain/repositories/report_repository.dart';
import 'package:meal_rescue/services/storage_service.dart';

// ── Auth ──────────────────────────────────────────────────────────────

/// Provides the [AuthRepository] implementation.
///
/// Phase 2: Using [FirebaseAuthRepository] backed by Firebase Auth + Firestore.
/// To revert to mock: swap with `MockAuthRepository()`.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return FirebaseAuthRepository();
});

// ── Donations ────────────────────────────────────────────────────────

/// Provides the [DonationRepository] implementation.
///
/// Phase 2: Using [FirebaseDonationRepository] backed by Cloud Firestore.
/// To revert to mock: swap with `MockDonationRepository()`.
final donationRepositoryProvider = Provider<DonationRepository>((ref) {
  return FirebaseDonationRepository();
});

// ── Storage ──────────────────────────────────────────────────────────

/// Provides the [StorageService] for image uploads.
final storageServiceProvider = Provider<StorageService>((ref) {
  return StorageService();
});

// ── Reports ──────────────────────────────────────────────────────────

/// Provides the [ReportRepository] implementation.
final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  return FirebaseReportRepository();
});
