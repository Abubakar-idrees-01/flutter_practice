import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../groups/data/group_models.dart';
import 'report_category.dart';

DateTime _date(Object? value) => DateTime.parse(value! as String).toLocal();

DateTime? _dateOrNull(Object? value) => value == null ? null : _date(value);

/// A ban's end. The server sends "infinity" for a permanent ban, which this
/// turns into null; [isBanned] callers check the separate flag.
DateTime? _banEnd(Object? value) =>
    (value == null || value == 'infinity') ? null : _date(value);

GroupVisibility _visibility(Object? value) => GroupVisibility.values.firstWhere(
  (v) => v.name == value,
  orElse: () => GroupVisibility.public,
);

GroupRole _groupRole(Object? value) => GroupRole.values.firstWhere(
  (r) => r.name == value,
  orElse: () => GroupRole.member,
);

class AdminStats {
  const AdminStats({
    required this.users,
    required this.newUsers,
    required this.groups,
    required this.tasks,
    required this.phones,
    required this.openReports,
    this.banned = 0,
  });

  factory AdminStats.fromJson(Map<String, dynamic> json) => AdminStats(
    users: json['users'] as int? ?? 0,
    newUsers: json['new_users_7d'] as int? ?? 0,
    groups: json['groups'] as int? ?? 0,
    tasks: json['tasks'] as int? ?? 0,
    phones: json['phones'] as int? ?? 0,
    openReports: json['open_reports'] as int? ?? 0,
    banned: json['banned'] as int? ?? 0,
  );

  final int users;
  final int newUsers;
  final int groups;
  final int tasks;
  final int phones;
  final int openReports;
  final int banned;
}

/// One report inside a case.
class CaseReport {
  const CaseReport({
    required this.id,
    required this.reason,
    required this.category,
    required this.createdAt,
    this.reporterName,
  });

  factory CaseReport.fromJson(Map<String, dynamic> json) => CaseReport(
    id: json['id'] as String,
    reason: json['reason'] as String,
    category: ReportCategory.fromCode(json['category'] as String?),
    createdAt: _date(json['created_at']),
    reporterName: json['reporter_name'] as String?,
  );

  final String id;
  final String reason;
  final ReportCategory category;
  final DateTime createdAt;
  final String? reporterName;
}

/// Every report about the same group, or the same member of a group.
class ReportCase {
  const ReportCase({
    required this.reportId,
    required this.groupName,
    required this.memberCount,
    required this.reportCount,
    required this.reporterCount,
    required this.categories,
    required this.priority,
    required this.firstAt,
    required this.lastAt,
    required this.reports,
    this.groupId,
    this.ownerName,
    this.reportedUserId,
    this.reportedUserName,
    this.warnedAt,
    this.resolution,
    this.resolvedAt,
  });

  factory ReportCase.fromJson(Map<String, dynamic> json) => ReportCase(
    reportId: json['report_id'] as String,
    groupId: json['group_id'] as String?,
    groupName: json['group_name'] as String,
    memberCount: json['member_count'] as int? ?? 0,
    ownerName: json['owner_name'] as String?,
    reportedUserId: json['reported_user_id'] as String?,
    reportedUserName: json['reported_user_name'] as String?,
    reportCount: json['report_count'] as int? ?? 0,
    reporterCount: json['reporter_count'] as int? ?? 0,
    categories: [
      for (final code in (json['categories'] as List<dynamic>? ?? const []))
        ReportCategory.fromCode(code as String),
    ],
    priority: ReportPriority.fromCode(json['priority'] as String?),
    firstAt: _date(json['first_at']),
    lastAt: _date(json['last_at']),
    warnedAt: _dateOrNull(json['warned_at']),
    resolution: json['resolution'] as String?,
    resolvedAt: _dateOrNull(json['resolved_at']),
    reports: [
      for (final row in (json['reports'] as List<dynamic>? ?? const []))
        CaseReport.fromJson(row as Map<String, dynamic>),
    ],
  );

  /// Any report in the case; actions on it apply to the whole case.
  final String reportId;

  /// Null once the group has been deleted.
  final String? groupId;
  final String groupName;
  final int memberCount;
  final String? ownerName;

  /// Set when the case is about one member rather than the whole group.
  final String? reportedUserId;
  final String? reportedUserName;
  final int reportCount;
  final int reporterCount;
  final List<ReportCategory> categories;
  final ReportPriority priority;
  final DateTime firstAt;
  final DateTime lastAt;
  final DateTime? warnedAt;
  final String? resolution;
  final DateTime? resolvedAt;
  final List<CaseReport> reports;

  bool get isAboutMember => reportedUserId != null;
}

enum ReportAction {
  dismiss('dismiss'),
  warn('warn'),
  ban('ban'),
  deleteGroup('delete_group');

  const ReportAction(this.code);

  final String code;
}

class AdminUser {
  const AdminUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.appRole,
    required this.plan,
    required this.createdAt,
    required this.isBanned,
    required this.groupCount,
    required this.reportCount,
    this.lastSignInAt,
    this.bannedUntil,
    this.banReason,
  });

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
    id: json['id'] as String,
    fullName: json['full_name'] as String? ?? '',
    email: json['email'] as String? ?? '',
    appRole: json['app_role'] as String? ?? 'user',
    plan: json['plan'] as String? ?? 'free',
    createdAt: _date(json['created_at']),
    lastSignInAt: _dateOrNull(json['last_sign_in_at']),
    isBanned: json['banned_until'] != null,
    bannedUntil: _banEnd(json['banned_until']),
    banReason: json['ban_reason'] as String?,
    groupCount: json['group_count'] as int? ?? 0,
    reportCount: json['report_count'] as int? ?? 0,
  );

  final String id;
  final String fullName;
  final String email;
  final String appRole;
  final String plan;
  final DateTime createdAt;
  final DateTime? lastSignInAt;
  final bool isBanned;

  /// Null while banned means the ban is permanent.
  final DateTime? bannedUntil;
  final String? banReason;
  final int groupCount;
  final int reportCount;

  String get displayName => fullName.isEmpty ? 'No name' : fullName;
  bool get isStaff => appRole != 'user';

  String get roleLabel => switch (appRole) {
    'super_admin' => 'Super admin',
    'moderator' => 'Moderator',
    _ => 'User',
  };
}

class AdminUserGroup {
  const AdminUserGroup({
    required this.groupId,
    required this.name,
    required this.visibility,
    required this.role,
    required this.memberCount,
  });

  factory AdminUserGroup.fromJson(Map<String, dynamic> json) => AdminUserGroup(
    groupId: json['group_id'] as String,
    name: json['name'] as String,
    visibility: _visibility(json['visibility']),
    role: _groupRole(json['role']),
    memberCount: json['member_count'] as int? ?? 0,
  );

  final String groupId;
  final String name;
  final GroupVisibility visibility;
  final GroupRole role;
  final int memberCount;
}

class AdminGroup {
  const AdminGroup({
    required this.id,
    required this.name,
    required this.description,
    required this.visibility,
    required this.ownerId,
    required this.memberCount,
    required this.taskCount,
    required this.openReportCount,
    required this.createdAt,
    this.ownerName,
  });

  factory AdminGroup.fromJson(Map<String, dynamic> json) => AdminGroup(
    id: json['id'] as String,
    name: json['name'] as String,
    description: json['description'] as String? ?? '',
    visibility: _visibility(json['visibility']),
    ownerId: json['owner_id'] as String,
    ownerName: json['owner_name'] as String?,
    memberCount: json['member_count'] as int? ?? 0,
    taskCount: json['task_count'] as int? ?? 0,
    openReportCount: json['open_report_count'] as int? ?? 0,
    createdAt: _date(json['created_at']),
  );

  final String id;
  final String name;
  final String description;
  final GroupVisibility visibility;
  final String ownerId;
  final String? ownerName;
  final int memberCount;
  final int taskCount;
  final int openReportCount;
  final DateTime createdAt;
}

class AdminGroupMember {
  const AdminGroupMember({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.role,
    required this.joinedAt,
  });

  factory AdminGroupMember.fromJson(Map<String, dynamic> json) =>
      AdminGroupMember(
        userId: json['user_id'] as String,
        fullName: json['full_name'] as String? ?? '',
        email: json['email'] as String? ?? '',
        role: _groupRole(json['role']),
        joinedAt: _date(json['joined_at']),
      );

  final String userId;
  final String fullName;
  final String email;
  final GroupRole role;
  final DateTime joinedAt;
}

class BannedAccount {
  const BannedAccount({
    required this.userId,
    required this.fullName,
    required this.email,
    required this.reason,
    required this.createdAt,
    this.bannedUntil,
    this.bannedByName,
  });

  factory BannedAccount.fromJson(Map<String, dynamic> json) => BannedAccount(
    userId: json['user_id'] as String,
    fullName: json['full_name'] as String? ?? '',
    email: json['email'] as String? ?? '',
    reason: json['reason'] as String? ?? '',
    bannedUntil: _banEnd(json['banned_until']),
    bannedByName: json['banned_by_name'] as String?,
    createdAt: _date(json['created_at']),
  );

  final String userId;
  final String fullName;
  final String email;
  final String reason;

  /// Null for a permanent ban.
  final DateTime? bannedUntil;
  final String? bannedByName;
  final DateTime createdAt;
}

class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    this.sentByName,
  });

  factory Announcement.fromJson(Map<String, dynamic> json) => Announcement(
    id: json['id'] as int,
    title: json['title'] as String,
    body: json['body'] as String,
    createdAt: _date(json['created_at']),
    sentByName: json['sent_by_name'] as String?,
  );

  final int id;
  final String title;
  final String body;
  final DateTime createdAt;
  final String? sentByName;
}

class AdminLogEntry {
  const AdminLogEntry({
    required this.id,
    required this.action,
    required this.summary,
    required this.createdAt,
    this.actorName,
  });

  factory AdminLogEntry.fromJson(Map<String, dynamic> json) => AdminLogEntry(
    id: json['id'] as int,
    action: json['action'] as String,
    summary: json['summary'] as String,
    actorName: json['actor_name'] as String?,
    createdAt: _date(json['created_at']),
  );

  final int id;
  final String action;
  final String summary;

  /// Null for automatic actions.
  final String? actorName;
  final DateTime createdAt;
}

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(supabaseProvider)),
);

final adminStatsProvider = FutureProvider.autoDispose<AdminStats>(
  (ref) => ref.watch(adminRepositoryProvider).stats(),
);

/// Open cases (true) or closed ones (false).
final reportCasesProvider = FutureProvider.autoDispose
    .family<List<ReportCase>, bool>(
      (ref, open) => ref.watch(adminRepositoryProvider).cases(open: open),
    );

final adminUsersProvider = FutureProvider.autoDispose
    .family<List<AdminUser>, String>(
      (ref, query) => ref.watch(adminRepositoryProvider).searchUsers(query),
    );

final adminUserGroupsProvider = FutureProvider.autoDispose
    .family<List<AdminUserGroup>, String>(
      (ref, userId) => ref.watch(adminRepositoryProvider).userGroups(userId),
    );

final adminGroupsProvider = FutureProvider.autoDispose
    .family<List<AdminGroup>, String>(
      (ref, query) => ref.watch(adminRepositoryProvider).searchGroups(query),
    );

final adminGroupMembersProvider = FutureProvider.autoDispose
    .family<List<AdminGroupMember>, String>(
      (ref, groupId) =>
          ref.watch(adminRepositoryProvider).groupMembers(groupId),
    );

final bannedAccountsProvider = FutureProvider.autoDispose<List<BannedAccount>>(
  (ref) => ref.watch(adminRepositoryProvider).bans(),
);

final announcementsProvider = FutureProvider.autoDispose<List<Announcement>>(
  (ref) => ref.watch(adminRepositoryProvider).announcements(),
);

final adminLogProvider = FutureProvider.autoDispose<List<AdminLogEntry>>(
  (ref) => ref.watch(adminRepositoryProvider).log(),
);

/// Refreshes everything on the admin screen after an action.
void refreshAdmin(WidgetRef ref) {
  ref
    ..invalidate(adminStatsProvider)
    ..invalidate(reportCasesProvider)
    ..invalidate(adminUsersProvider)
    ..invalidate(adminUserGroupsProvider)
    ..invalidate(adminGroupsProvider)
    ..invalidate(adminGroupMembersProvider)
    ..invalidate(bannedAccountsProvider)
    ..invalidate(announcementsProvider)
    ..invalidate(adminLogProvider);
}

/// Staff tools. The server refuses every call here for non-staff accounts,
/// and the super-admin-only ones for moderators.
class AdminRepository {
  AdminRepository(this._client);

  final SupabaseClient _client;

  Future<List<T>> _list<T>(
    String function,
    T Function(Map<String, dynamic>) parse, [
    Map<String, dynamic>? params,
  ]) async {
    final rows = await _client.rpc(function, params: params) as List<dynamic>;
    return [for (final row in rows) parse(row as Map<String, dynamic>)];
  }

  Future<AdminStats> stats() async {
    final json = await _client.rpc('admin_stats');
    return AdminStats.fromJson(json as Map<String, dynamic>);
  }

  Future<List<ReportCase>> cases({required bool open}) =>
      _list('list_report_cases', ReportCase.fromJson, {'p_open': open});

  /// [banDays] null with [ReportAction.ban] or [ReportAction.warn] means a
  /// permanent ban.
  Future<void> act(
    String reportId,
    ReportAction action, {
    int? banDays,
    String? note,
  }) {
    return _client.rpc(
      'act_on_report',
      params: {
        'p_report_id': reportId,
        'p_action': action.code,
        'p_ban_days': banDays,
        'p_note': note,
      },
    );
  }

  Future<List<AdminUser>> searchUsers(String query) =>
      _list('admin_search_users', AdminUser.fromJson, {'p_query': query});

  Future<List<AdminUserGroup>> userGroups(String userId) => _list(
    'admin_user_groups',
    AdminUserGroup.fromJson,
    {'p_user_id': userId},
  );

  /// [role] is `moderator` or `user`. Super admin only.
  Future<void> setRole(String userId, String role) => _client.rpc(
    'admin_set_role',
    params: {'p_user_id': userId, 'p_role': role},
  );

  /// [days] null bans permanently.
  Future<void> banUser(String userId, int? days, String reason) => _client.rpc(
    'admin_ban_user',
    params: {'p_user_id': userId, 'p_days': days, 'p_reason': reason},
  );

  Future<void> unbanUser(String userId) =>
      _client.rpc('admin_unban_user', params: {'p_user_id': userId});

  Future<void> warnUser(String userId, String message, int? banDays) =>
      _client.rpc(
        'admin_warn_user',
        params: {
          'p_user_id': userId,
          'p_message': message,
          'p_ban_days': banDays,
        },
      );

  Future<List<BannedAccount>> bans() =>
      _list('admin_list_bans', BannedAccount.fromJson);

  Future<List<AdminGroup>> searchGroups(String query) =>
      _list('admin_search_groups', AdminGroup.fromJson, {'p_query': query});

  Future<List<AdminGroupMember>> groupMembers(String groupId) => _list(
    'admin_group_members',
    AdminGroupMember.fromJson,
    {'p_group_id': groupId},
  );

  Future<void> deleteGroup(String groupId, String reason) => _client.rpc(
    'admin_delete_group',
    params: {'p_group_id': groupId, 'p_reason': reason},
  );

  /// Returns how many people have a phone linked to get it as a push.
  Future<int> sendAnnouncement(String title, String body) async {
    final reach = await _client.rpc(
      'admin_send_announcement',
      params: {'p_title': title, 'p_body': body},
    );
    return reach as int? ?? 0;
  }

  Future<List<Announcement>> announcements() =>
      _list('admin_list_announcements', Announcement.fromJson);

  Future<List<AdminLogEntry>> log() =>
      _list('admin_list_log', AdminLogEntry.fromJson);
}
