/// **Domain Layer – Report Entity**
///
/// Represents a user report submitted by either a Donor or NGO.
library;

import 'package:flutter/foundation.dart';

@immutable
class ReportEntity {
  final String id;
  final String reportedBy; // ID of the user submitting the report
  final String reportedUser; // ID of the user being reported
  final String donationId; // The ID of the related donation
  final String reason; // The reason for the report
  final String status; // e.g., 'pending', 'reviewed', 'resolved'
  final DateTime createdAt;

  const ReportEntity({
    required this.id,
    required this.reportedBy,
    required this.reportedUser,
    required this.donationId,
    required this.reason,
    required this.status,
    required this.createdAt,
  });

  ReportEntity copyWith({
    String? id,
    String? reportedBy,
    String? reportedUser,
    String? donationId,
    String? reason,
    String? status,
    DateTime? createdAt,
  }) {
    return ReportEntity(
      id: id ?? this.id,
      reportedBy: reportedBy ?? this.reportedBy,
      reportedUser: reportedUser ?? this.reportedUser,
      donationId: donationId ?? this.donationId,
      reason: reason ?? this.reason,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReportEntity &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
