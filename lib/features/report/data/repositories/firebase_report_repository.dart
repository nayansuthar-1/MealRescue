/// **Data Layer – Firebase Report Repository**
///
/// Real implementation of [ReportRepository] using Cloud Firestore.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:meal_rescue/features/report/domain/entities/report_entity.dart';
import 'package:meal_rescue/features/report/domain/repositories/report_repository.dart';

class FirebaseReportRepository implements ReportRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _reports =>
      _firestore.collection('reports');

  @override
  Future<ReportEntity> createReport({
    required String reportedBy,
    required String reportedUser,
    required String donationId,
    required String reason,
  }) async {
    try {
      // Automatically generate ID and set timestamp
      final docRef = await _reports.add({
        'reportedByUserId': reportedBy,
        'targetUserId': reportedUser,
        'donationId': donationId,
        'reason': reason,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Return the complete entity
      return ReportEntity(
        id: docRef.id,
        reportedBy: reportedBy,
        reportedUser: reportedUser,
        donationId: donationId,
        reason: reason,
        status: 'pending',
        createdAt: DateTime.now(),
      );
    } catch (e) {
      throw Exception('Failed to submit report: $e');
    }
  }
}
