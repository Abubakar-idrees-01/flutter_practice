import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import 'group_models.dart';

final groupRepositoryProvider = Provider<GroupRepository>(
  (ref) => GroupRepository(ref.watch(supabaseProvider)),
);

/// Groups the signed-in user belongs to. Empty when signed out.
final myGroupsProvider = FutureProvider<List<GroupSummary>>((ref) async {
  if (ref.watch(currentUserProvider) == null) return const [];
  return ref.watch(groupRepositoryProvider).myGroups();
});

/// One of the user's groups, or null if they are not a member.
final groupProvider = FutureProvider.autoDispose.family<GroupSummary?, String>((
  ref,
  id,
) async {
  final groups = await ref.watch(myGroupsProvider.future);
  for (final group in groups) {
    if (group.id == id) return group;
  }
  return null;
});

final groupMembersProvider = FutureProvider.autoDispose
    .family<List<GroupMember>, String>(
      (ref, groupId) => ref.watch(groupRepositoryProvider).members(groupId),
    );

final groupSearchProvider = FutureProvider.autoDispose
    .family<List<GroupSearchResult>, String>(
      (ref, query) => ref.watch(groupRepositoryProvider).search(query),
    );

/// People blocked from a group. Only the owner and admins may ask.
final blockedMembersProvider = FutureProvider.autoDispose
    .family<List<BlockedMember>, String>(
      (ref, groupId) =>
          ref.watch(groupRepositoryProvider).blockedMembers(groupId),
    );

/// The group's activity log. Empty for anyone but the owner and admins.
final groupActivityProvider = FutureProvider.autoDispose
    .family<List<ActivityEntry>, String>(
      (ref, groupId) => ref.watch(groupRepositoryProvider).activity(groupId),
    );

/// All sensitive group changes go through database functions, which check the
/// caller's role on the server.
class GroupRepository {
  GroupRepository(this._client);

  final SupabaseClient _client;

  Future<List<GroupSummary>> myGroups() async {
    final rows = await _client.rpc('my_groups') as List<dynamic>;
    return [
      for (final row in rows)
        GroupSummary.fromJson(row as Map<String, dynamic>),
    ];
  }

  Future<List<GroupSearchResult>> search(String query) async {
    final rows = await _client.rpc(
      'search_groups',
      params: {'p_query': query},
    ) as List<dynamic>;
    return [
      for (final row in rows)
        GroupSearchResult.fromJson(row as Map<String, dynamic>),
    ];
  }

  /// Returns the id of the new group.
  Future<String> create({
    required String name,
    required String description,
    required GroupVisibility visibility,
    String? password,
  }) async {
    final id = await _client.rpc(
      'create_group',
      params: {
        'p_name': name,
        'p_description': description,
        'p_visibility': visibility.name,
        'p_password': password,
      },
    );
    return id as String;
  }

  Future<JoinResult> join(String groupId, {String? password}) async {
    final status = await _client.rpc(
      'join_group',
      params: {'p_group_id': groupId, 'p_password': password},
    );
    return JoinResult.parse(status as String);
  }

  /// Returns the id of the joined group.
  Future<String> joinByInvite(String code) async {
    final id = await _client.rpc(
      'join_group_by_invite',
      params: {'p_code': code},
    );
    return id as String;
  }

  Future<String> inviteCode(String groupId) async {
    final code = await _client.rpc(
      'get_invite_code',
      params: {'p_group_id': groupId},
    );
    return code as String;
  }

  Future<String> regenerateInviteCode(String groupId) async {
    final code = await _client.rpc(
      'regenerate_invite_code',
      params: {'p_group_id': groupId},
    );
    return code as String;
  }

  Future<List<GroupMember>> members(String groupId) async {
    final rows = await _client
        .from('group_members')
        .select('user_id, role, profiles(full_name)')
        .eq('group_id', groupId);
    final members = [for (final row in rows) GroupMember.fromJson(row)];
    members.sort((a, b) {
      final byRole = a.role.index.compareTo(b.role.index);
      if (byRole != 0) return byRole;
      return a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase());
    });
    return members;
  }

  Future<void> setMemberRole(String groupId, String userId, GroupRole role) {
    return _client.rpc(
      'set_member_role',
      params: {'p_group_id': groupId, 'p_user_id': userId, 'p_role': role.name},
    );
  }

  /// [block] also stops them from joining again.
  Future<void> removeMember(
    String groupId,
    String userId, {
    bool block = false,
  }) {
    return _client.rpc(
      'remove_member',
      params: {'p_group_id': groupId, 'p_user_id': userId, 'p_block': block},
    );
  }

  Future<List<BlockedMember>> blockedMembers(String groupId) async {
    final rows = await _client.rpc(
      'list_blocked_members',
      params: {'p_group_id': groupId},
    ) as List<dynamic>;
    return [
      for (final row in rows)
        BlockedMember.fromJson(row as Map<String, dynamic>),
    ];
  }

  Future<void> unblock(String groupId, String userId) {
    return _client.rpc(
      'unblock_member',
      params: {'p_group_id': groupId, 'p_user_id': userId},
    );
  }

  /// Reports the group, or one member of it when [userId] is given.
  Future<void> report(
    String groupId,
    String reason, {
    required String category,
    String? userId,
  }) {
    return _client.rpc(
      'submit_report',
      params: {
        'p_group_id': groupId,
        'p_reason': reason,
        'p_user_id': userId,
        'p_category': category,
      },
    );
  }

  Future<List<ActivityEntry>> activity(String groupId) async {
    final rows = await _client
        .from('group_activity')
        .select('kind, summary, created_at')
        .eq('group_id', groupId)
        .order('id', ascending: false)
        .limit(100);
    return [for (final row in rows) ActivityEntry.fromJson(row)];
  }

  Future<void> leave(String groupId) {
    return _client.rpc('leave_group', params: {'p_group_id': groupId});
  }

  Future<void> delete(String groupId) {
    return _client.from('groups').delete().eq('id', groupId);
  }

  Future<void> updateDetails(
    String groupId, {
    required String name,
    required String description,
    required bool membersCanCreateTasks,
  }) {
    return _client
        .from('groups')
        .update({
          'name': name,
          'description': description,
          'members_can_create_tasks': membersCanCreateTasks,
        })
        .eq('id', groupId);
  }

  /// [password] may be null to keep the current password of a private group.
  Future<void> setAccess(
    String groupId, {
    required GroupVisibility visibility,
    String? password,
  }) {
    return _client.rpc(
      'set_group_access',
      params: {
        'p_group_id': groupId,
        'p_visibility': visibility.name,
        'p_password': password,
      },
    );
  }
}
