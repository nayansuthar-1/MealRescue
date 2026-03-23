/// **Domain Layer – Report Repository**
///
/// Interface for report-related data operations.
library;

import 'package:meal_rescue/features/report/domain/entities/report_entity.dart';

abstract class ReportRepository {
  /// Submits a new report.
  Future<ReportEntity> createReport({
    required String reportedBy,
    required String reportedUser,
    required String donationId,
    required String reason,
  });
}
