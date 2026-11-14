import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';

class AdminStats {
  const AdminStats({
    required this.users,
    required this.newUsers,
    required this.groups,
    required this.tasks,
    required this.phones,
    required this.openReports,
  });

  factory AdminStats.fromJson(Map<String, dynamic> json) => AdminStats(
    users: json['users'] as int? ?? 0,
    newUsers: json['new_users_7d'] as int? ?? 0,
    groups: json['groups'] as int? ?? 0,
    tasks: json['tasks'] as int? ?? 0,
    phones: json['phones'] as int? ?? 0,
    openReports: json['open_reports'] as int? ?? 0,
  );

  final int users;
  final int newUsers;
  final int groups;
  final int tasks;
  final int phones;
  final int openReports;
}

class Report {
  const Report({
    required this.id,
    required this.reason,
    required this.groupName,
    required this.createdAt,
    required this.memberCount,
    this.groupId,
    this.reporterName,
    this.reportedUserId,
    this.reportedUserName,
    this.resolution,
  });

  factory Report.fromJson(Map<String, dynamic> json) => Report(
    id: json['id'] as String,
    reason: json['reason'] as String,
    groupName: json['group_name'] as String,
    createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    memberCount: json['member_count'] as int? ?? 0,
    groupId: json['group_id'] as String?,
    reporterName: json['reporter_name'] as String?,
    reportedUserId: json['reported_user_id'] as String?,
    reportedUserName: json['reported_user_name'] as String?,
    resolution: json['resolution'] as String?,
  );

  final String id;
  final String reason;
  final String groupName;
  final DateTime createdAt;
  final int memberCount;

  /// Null once the group has been deleted.
  final String? groupId;
  final String? reporterName;

  /// Set when the report is about one member rather than the whole group.
  final String? reportedUserId;
  final String? reportedUserName;
  final String? resolution;

  bool get isAboutMember => reportedUserId != null;
}

enum ReportAction {
  dismiss('dismiss'),
  deleteGroup('delete_group'),
  banUser('ban_user');

  const ReportAction(this.code);

  final String code;
}

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(supabaseProvider)),
);

final adminStatsProvider = FutureProvider.autoDispose<AdminStats>(
  (ref) => ref.watch(adminRepositoryProvider).stats(),
);

/// Reports by status: `open` or `resolved`.
final reportsProvider = FutureProvider.autoDispose.family<List<Report>, String>(
  (ref, status) => ref.watch(adminRepositoryProvider).reports(status),
);

/// Staff tools. The server refuses every call here for non-staff accounts.
class AdminRepository {
  AdminRepository(this._client);

  final SupabaseClient _client;

  Future<AdminStats> stats() async {
    final json = await _client.rpc('admin_stats');
    return AdminStats.fromJson(json as Map<String, dynamic>);
  }

  Future<List<Report>> reports(String status) async {
    final rows = await _client.rpc(
      'list_reports',
      params: {'p_status': status},
    ) as List<dynamic>;
    return [
      for (final row in rows) Report.fromJson(row as Map<String, dynamic>),
    ];
  }

  Future<void> resolve(String reportId, ReportAction action) {
    return _client.rpc(
      'resolve_report',
      params: {'p_report_id': reportId, 'p_action': action.code},
    );
  }
}
