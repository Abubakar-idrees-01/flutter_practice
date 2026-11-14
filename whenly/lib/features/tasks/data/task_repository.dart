import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../groups/data/group_repository.dart';
import 'task_models.dart';

final taskRepositoryProvider = Provider<TaskRepository>(
  (ref) => TaskRepository(ref.watch(supabaseProvider)),
);

/// The signed-in user's own to-do list across all their groups.
final myTasksProvider = FutureProvider<List<Task>>((ref) async {
  if (ref.watch(currentUserProvider) == null) return const [];
  return ref.watch(taskRepositoryProvider).myTasks();
});

final groupTasksProvider = FutureProvider.autoDispose
    .family<List<Task>, String>(
      (ref, groupId) => ref.watch(taskRepositoryProvider).groupTasks(groupId),
    );

/// Null when the task was deleted or the user can no longer see it.
final taskProvider = FutureProvider.autoDispose.family<Task?, String>(
  (ref, taskId) => ref.watch(taskRepositoryProvider).task(taskId),
);

final taskProgressProvider = FutureProvider.autoDispose
    .family<List<TaskProgressEntry>, String>(
      (ref, taskId) => ref.watch(taskRepositoryProvider).progress(taskId),
    );

final taskCommentsProvider = FutureProvider.autoDispose
    .family<List<TaskComment>, String>(
      (ref, taskId) => ref.watch(taskRepositoryProvider).comments(taskId),
    );

/// Reloads everything that shows task data, after any task change.
void refreshTasks(WidgetRef ref) {
  ref.invalidate(myTasksProvider);
  ref.invalidate(groupTasksProvider);
  ref.invalidate(taskProvider);
  ref.invalidate(taskProgressProvider);
  ref.invalidate(myGroupsProvider);
}

class TaskRepository {
  TaskRepository(this._client);

  final SupabaseClient _client;

  Future<List<Task>> _list(Map<String, dynamic> params) async {
    final rows =
        await _client.rpc('list_tasks', params: params) as List<dynamic>;
    return [for (final row in rows) Task.fromJson(row as Map<String, dynamic>)];
  }

  Future<List<Task>> myTasks() => _list(const {});

  Future<List<Task>> groupTasks(String groupId) =>
      _list({'p_group_id': groupId});

  Future<Task?> task(String taskId) async {
    final tasks = await _list({'p_task_id': taskId});
    return tasks.isEmpty ? null : tasks.first;
  }

  Future<void> create(String groupId, TaskDraft draft) {
    return _client.from('tasks').insert({
      ...draft.toJson(),
      'group_id': groupId,
      'created_by': _client.auth.currentUser!.id,
    });
  }

  Future<void> update(String taskId, TaskDraft draft) {
    return _client.from('tasks').update(draft.toJson()).eq('id', taskId);
  }

  Future<void> delete(String taskId) {
    return _client.from('tasks').delete().eq('id', taskId);
  }

  Future<void> setDone(String taskId, {required bool done}) {
    return _client.rpc(
      'set_task_done',
      params: {'p_task_id': taskId, 'p_done': done},
    );
  }

  Future<void> snooze(String taskId, DateTime until) {
    return _client.rpc(
      'snooze_task',
      params: {'p_task_id': taskId, 'p_until': until.toUtc().toIso8601String()},
    );
  }

  Future<List<TaskProgressEntry>> progress(String taskId) async {
    final rows = await _client.rpc(
      'task_progress',
      params: {'p_task_id': taskId},
    ) as List<dynamic>;
    return [
      for (final row in rows)
        TaskProgressEntry.fromJson(row as Map<String, dynamic>),
    ];
  }

  Future<List<TaskComment>> comments(String taskId) async {
    final rows = await _client
        .from('task_comments')
        .select('id, body, user_id, created_at, profiles(full_name)')
        .eq('task_id', taskId)
        .order('created_at');
    return [for (final row in rows) TaskComment.fromJson(row)];
  }

  Future<void> addComment(String taskId, String body) {
    return _client.from('task_comments').insert({
      'task_id': taskId,
      'body': body,
      'user_id': _client.auth.currentUser!.id,
    });
  }

  Future<void> deleteComment(String commentId) {
    return _client.from('task_comments').delete().eq('id', commentId);
  }
}
