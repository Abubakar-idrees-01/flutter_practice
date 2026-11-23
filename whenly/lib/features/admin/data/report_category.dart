import 'package:flutter/material.dart';

/// What a report is about. The codes match the server's `report_category`.
enum ReportCategory {
  spam('spam', 'Spam or advertising', ReportPriority.low),
  harassment('harassment', 'Harassment or hate', ReportPriority.high),
  inappropriate(
    'inappropriate',
    'Inappropriate content',
    ReportPriority.medium,
  ),
  scam('scam', 'Scam or fraud', ReportPriority.high),
  other('other', 'Something else', ReportPriority.low);

  const ReportCategory(this.code, this.label, this.priority);

  final String code;
  final String label;

  /// How important a report of this type is on its own. The server also
  /// raises a case to high once 5 or more people have reported it.
  final ReportPriority priority;

  static ReportCategory fromCode(String? code) => values.firstWhere(
    (category) => category.code == code,
    orElse: () => ReportCategory.other,
  );
}

enum ReportPriority {
  high('high', 'High'),
  medium('medium', 'Medium'),
  low('low', 'Low');

  const ReportPriority(this.code, this.label);

  final String code;
  final String label;

  Color color(ColorScheme scheme) => switch (this) {
    ReportPriority.high => scheme.error,
    ReportPriority.medium => const Color(0xFFE8890C),
    ReportPriority.low => const Color(0xFF2E9E5B),
  };

  static ReportPriority fromCode(String? code) => values.firstWhere(
    (priority) => priority.code == code,
    orElse: () => ReportPriority.low,
  );
}
