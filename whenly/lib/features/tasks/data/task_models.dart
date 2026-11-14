enum TaskPriority {
  low,
  medium,
  high;

  String get label => switch (this) {
    TaskPriority.low => 'Low',
    TaskPriority.medium => 'Medium',
    TaskPriority.high => 'High',
  };
}

enum TaskRecurrence {
  none,
  daily,
  weekly,
  monthly;

  String get label => switch (this) {
    TaskRecurrence.none => 'Does not repeat',
    TaskRecurrence.daily => 'Every day',
    TaskRecurrence.weekly => 'Every week',
    TaskRecurrence.monthly => 'Every month',
  };
}

enum TaskStatus { todo, snoozed, overdue, done }

class Task {
  const Task({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.title,
    required this.description,
    required this.priority,
    required this.recurrence,
    required this.ringAlarm,
    required this.showProgress,
    required this.canSeeProgress,
    required this.canAct,
    required this.canEdit,
    required this.canManage,
    this.doneCount,
    this.targetCount,
    this.dueAt,
    this.remindAt,
    this.assignedTo,
    this.assigneeName,
    this.myCompletedAt,
    this.mySnoozedUntil,
  });

  factory Task.fromJson(Map<String, dynamic> json) {
    DateTime? time(String key) {
      final value = json[key] as String?;
      return value == null ? null : DateTime.parse(value).toLocal();
    }

    final assignee = json['assignee_name'] as String?;
    return Task(
      id: json['id'] as String,
      groupId: json['group_id'] as String,
      groupName: json['group_name'] as String? ?? '',
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      priority: TaskPriority.values.byName(json['priority'] as String),
      recurrence: TaskRecurrence.values.byName(json['recurrence'] as String),
      dueAt: time('due_at'),
      remindAt: time('remind_at'),
      assignedTo: json['assigned_to'] as String?,
      assigneeName: (assignee == null || assignee.isEmpty) ? null : assignee,
      myCompletedAt: time('my_completed_at'),
      mySnoozedUntil: time('my_snoozed_until'),
      ringAlarm: json['ring_alarm'] as bool? ?? false,
      showProgress: json['show_progress'] as bool? ?? false,
      canSeeProgress: json['can_see_progress'] as bool? ?? false,
      doneCount: json['done_count'] as int?,
      targetCount: json['target_count'] as int?,
      canManage: json['can_manage'] as bool? ?? false,
      canAct: json['can_act'] as bool? ?? false,
      canEdit: json['can_edit'] as bool? ?? false,
    );
  }

  final String id;
  final String groupId;
  final String groupName;
  final String title;
  final String description;
  final TaskPriority priority;
  final TaskRecurrence recurrence;
  final DateTime? dueAt;
  final DateTime? remindAt;

  /// Null when the task is for every member of the group.
  final String? assignedTo;
  final String? assigneeName;
  final DateTime? myCompletedAt;
  final DateTime? mySnoozedUntil;

  /// How many of the people it is for have finished it.
  /// Null when the user may not see progress; the server then does not send
  /// the numbers at all.
  final int? doneCount;
  final int? targetCount;

  /// Whether phones ring like an alarm clock at the reminder time.
  final bool ringAlarm;

  /// Whether an owner/admin lets every member see who has finished.
  final bool showProgress;

  /// Whether the signed-in user may see other people's progress: always for
  /// the owner and admins, for members only when [showProgress] is on.
  final bool canSeeProgress;

  /// Whether the signed-in user is the group's owner or an admin.
  final bool canManage;

  /// Whether the signed-in user may mark it done or snooze it.
  final bool canAct;
  final bool canEdit;

  bool get isForEveryone => assignedTo == null;

  String get assigneeLabel =>
      isForEveryone ? 'Everyone' : (assigneeName ?? 'One member');

  /// Done from the viewer's side: their own tick when the task is theirs,
  /// otherwise whether everyone it is for has finished. Someone else's task
  /// whose progress is private always looks open.
  bool get isDone {
    if (canAct) return myCompletedAt != null;
    final done = doneCount;
    final target = targetCount;
    return done != null && target != null && done >= target;
  }

  TaskStatus status(DateTime now) {
    if (isDone) return TaskStatus.done;
    if (dueAt != null && dueAt!.isBefore(now)) return TaskStatus.overdue;
    if (mySnoozedUntil != null && mySnoozedUntil!.isAfter(now)) {
      return TaskStatus.snoozed;
    }
    return TaskStatus.todo;
  }
}

/// The editable fields of a task, used when creating or updating one.
class TaskDraft {
  const TaskDraft({
    required this.title,
    required this.description,
    required this.priority,
    required this.recurrence,
    this.ringAlarm = false,
    this.dueAt,
    this.remindAt,
    this.assignedTo,
    this.showProgress,
  });

  final String title;
  final String description;
  final TaskPriority priority;
  final TaskRecurrence recurrence;
  final DateTime? dueAt;
  final DateTime? remindAt;
  final String? assignedTo;
  final bool ringAlarm;

  /// Only set by owners and admins. Null leaves the setting untouched, which
  /// members need because the server rejects their changes to it.
  final bool? showProgress;

  Map<String, dynamic> toJson() => {
    'title': title,
    'description': description,
    'priority': priority.name,
    'recurrence': recurrence.name,
    'due_at': dueAt?.toUtc().toIso8601String(),
    'remind_at': remindAt?.toUtc().toIso8601String(),
    'assigned_to': assignedTo,
    'ring_alarm': ringAlarm,
    'show_progress': ?showProgress,
  };
}

class TaskProgressEntry {
  const TaskProgressEntry({
    required this.userId,
    required this.fullName,
    this.completedAt,
  });

  factory TaskProgressEntry.fromJson(Map<String, dynamic> json) {
    final name = json['full_name'] as String? ?? '';
    final completed = json['completed_at'] as String?;
    return TaskProgressEntry(
      userId: json['user_id'] as String,
      fullName: name.isEmpty ? 'Unnamed member' : name,
      completedAt: completed == null
          ? null
          : DateTime.parse(completed).toLocal(),
    );
  }

  final String userId;
  final String fullName;
  final DateTime? completedAt;

  bool get isDone => completedAt != null;
}

class TaskComment {
  const TaskComment({
    required this.id,
    required this.body,
    required this.authorName,
    required this.createdAt,
    this.authorId,
  });

  factory TaskComment.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'] as Map<String, dynamic>?;
    final name = profile?['full_name'] as String? ?? '';
    return TaskComment(
      id: json['id'] as String,
      body: json['body'] as String,
      authorId: json['user_id'] as String?,
      authorName: name.isEmpty ? 'Former member' : name,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }

  final String id;
  final String body;

  /// Null when the author's account no longer exists.
  final String? authorId;
  final String authorName;
  final DateTime createdAt;
}
