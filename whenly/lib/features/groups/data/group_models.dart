enum GroupVisibility {
  public,
  private,
  hidden;

  String get label => switch (this) {
    GroupVisibility.public => 'Public',
    GroupVisibility.private => 'Private',
    GroupVisibility.hidden => 'Hidden',
  };

  String get explanation => switch (this) {
    GroupVisibility.public => 'Anyone can find and join this group.',
    GroupVisibility.private =>
      'Anyone can find it, but joining needs the password.',
    GroupVisibility.hidden =>
      'Nobody can find it. People join only with your invite code.',
  };
}

enum GroupRole {
  owner,
  admin,
  member,
  viewer;

  String get label => switch (this) {
    GroupRole.owner => 'Owner',
    GroupRole.admin => 'Admin',
    GroupRole.member => 'Member',
    GroupRole.viewer => 'Viewer',
  };

  bool get isManager => this == GroupRole.owner || this == GroupRole.admin;
}

/// A group the signed-in user belongs to.
class GroupSummary {
  const GroupSummary({
    required this.id,
    required this.name,
    required this.description,
    required this.visibility,
    required this.membersCanCreateTasks,
    required this.myRole,
    required this.memberCount,
    required this.openTaskCount,
  });

  factory GroupSummary.fromJson(Map<String, dynamic> json) => GroupSummary(
    id: json['id'] as String,
    name: json['name'] as String,
    description: json['description'] as String? ?? '',
    visibility: GroupVisibility.values.byName(json['visibility'] as String),
    membersCanCreateTasks: json['members_can_create_tasks'] as bool? ?? false,
    myRole: GroupRole.values.byName(json['my_role'] as String),
    memberCount: json['member_count'] as int? ?? 0,
    openTaskCount: json['open_task_count'] as int? ?? 0,
  );

  final String id;
  final String name;
  final String description;
  final GroupVisibility visibility;
  final bool membersCanCreateTasks;
  final GroupRole myRole;
  final int memberCount;
  final int openTaskCount;

  bool get canCreateTasks =>
      myRole.isManager || (myRole == GroupRole.member && membersCanCreateTasks);
}

/// A group the user could join, as shown in search.
class GroupSearchResult {
  const GroupSearchResult({
    required this.id,
    required this.name,
    required this.description,
    required this.visibility,
    required this.memberCount,
  });

  factory GroupSearchResult.fromJson(Map<String, dynamic> json) =>
      GroupSearchResult(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String? ?? '',
        visibility: GroupVisibility.values.byName(json['visibility'] as String),
        memberCount: json['member_count'] as int? ?? 0,
      );

  final String id;
  final String name;
  final String description;
  final GroupVisibility visibility;
  final int memberCount;
}

class GroupMember {
  const GroupMember({
    required this.userId,
    required this.fullName,
    required this.role,
  });

  factory GroupMember.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>?;
    final name = profile?['full_name'] as String? ?? '';
    return GroupMember(
      userId: json['user_id'] as String,
      fullName: name.isEmpty ? 'Unnamed member' : name,
      role: GroupRole.values.byName(json['role'] as String),
    );
  }

  final String userId;
  final String fullName;
  final GroupRole role;
}

enum JoinResult {
  joined,
  alreadyMember,
  notFound,
  wrongPassword,
  tooManyAttempts;

  static JoinResult parse(String status) => switch (status) {
    'joined' => JoinResult.joined,
    'already_member' => JoinResult.alreadyMember,
    'wrong_password' => JoinResult.wrongPassword,
    'too_many_attempts' => JoinResult.tooManyAttempts,
    _ => JoinResult.notFound,
  };
}

class BlockedMember {
  const BlockedMember({required this.userId, required this.fullName});

  factory BlockedMember.fromJson(Map<String, dynamic> json) {
    final name = json['full_name'] as String? ?? '';
    return BlockedMember(
      userId: json['user_id'] as String,
      fullName: name.isEmpty ? 'Unnamed member' : name,
    );
  }

  final String userId;
  final String fullName;
}

/// One line of a group's activity log.
class ActivityEntry {
  const ActivityEntry({
    required this.kind,
    required this.summary,
    required this.createdAt,
  });

  factory ActivityEntry.fromJson(Map<String, dynamic> json) => ActivityEntry(
    kind: json['kind'] as String,
    summary: json['summary'] as String,
    createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
  );

  final String kind;
  final String summary;
  final DateTime createdAt;
}
