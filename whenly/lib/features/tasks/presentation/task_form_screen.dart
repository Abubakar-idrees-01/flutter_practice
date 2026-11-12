import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/dates.dart';
import '../../../core/utils/feedback.dart';
import '../../../core/widgets/app_background.dart';
import '../../../core/widgets/art3d.dart';
import '../../groups/data/group_models.dart';
import '../../groups/data/group_repository.dart';
import '../data/task_models.dart';
import '../data/task_repository.dart';

/// When to remind, relative to the deadline.
enum _Reminder {
  none('No reminder', null),
  atDeadline('At the deadline', Duration.zero),
  tenMinutes('10 minutes before', Duration(minutes: 10)),
  oneHour('1 hour before', Duration(hours: 1)),
  oneDay('1 day before', Duration(days: 1)),
  custom('Pick a time', null);

  const _Reminder(this.label, this.before);

  final String label;
  final Duration? before;

  static _Reminder forTask(Task task) {
    final remind = task.remindAt;
    if (remind == null) return _Reminder.none;
    final due = task.dueAt;
    if (due != null) {
      final gap = due.difference(remind);
      for (final option in _Reminder.values) {
        if (option.before == gap) return option;
      }
    }
    return _Reminder.custom;
  }
}

/// Creates a task in [groupId], or edits [taskId] when it is given.
class TaskFormScreen extends ConsumerWidget {
  const TaskFormScreen.create({super.key, required String this.groupId})
    : taskId = null;

  const TaskFormScreen.edit({super.key, required String this.taskId})
    : groupId = null;

  final String? groupId;
  final String? taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (taskId == null) {
      return AppScaffold(
        appBar: AppBar(title: const Text('New task')),
        body: _TaskForm(groupId: groupId!),
      );
    }

    final task = ref.watch(taskProvider(taskId!));
    return AppScaffold(
      appBar: AppBar(title: const Text('Edit task')),
      body: task.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyState(
          art: Art.cloud,
          title: 'Could not load this task',
          message: friendlyError(error),
        ),
        data: (task) => task == null
            ? const EmptyState(art: Art.ghost, title: 'Task not available')
            : _TaskForm(groupId: task.groupId, task: task),
      ),
    );
  }
}

class _TaskForm extends ConsumerStatefulWidget {
  const _TaskForm({required this.groupId, this.task});

  final String groupId;
  final Task? task;

  @override
  ConsumerState<_TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends ConsumerState<_TaskForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.task?.title);
  late final _description = TextEditingController(
    text: widget.task?.description,
  );
  late TaskPriority _priority = widget.task?.priority ?? TaskPriority.medium;
  late TaskRecurrence _recurrence =
      widget.task?.recurrence ?? TaskRecurrence.none;
  late String? _assignedTo = widget.task?.assignedTo;
  late DateTime? _dueAt = widget.task?.dueAt;
  late _Reminder _reminder = widget.task == null
      ? _Reminder.none
      : _Reminder.forTask(widget.task!);
  late DateTime? _customRemindAt = widget.task?.remindAt;
  late bool _showProgress = widget.task?.showProgress ?? false;
  late bool _ringAlarm = widget.task?.ringAlarm ?? false;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  DateTime? get _remindAt => switch (_reminder) {
    _Reminder.none => null,
    _Reminder.custom => _customRemindAt,
    _ => _dueAt?.subtract(_reminder.before!),
  };

  Future<DateTime?> _pickDateTime(DateTime? initial) async {
    final now = DateTime.now();
    final start = initial ?? now.add(const Duration(hours: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: start.isBefore(now) ? now : start,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(start),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _pickDeadline() async {
    final picked = await _pickDateTime(_dueAt);
    if (picked == null) return;
    setState(() {
      // A first deadline gets a sensible reminder by default.
      if (_dueAt == null && _reminder == _Reminder.none) {
        _reminder = _Reminder.oneHour;
      }
      _dueAt = picked;
    });
  }

  void _clearDeadline() {
    setState(() {
      _dueAt = null;
      _recurrence = TaskRecurrence.none;
      // Relative reminders mean nothing without a deadline.
      if (_reminder.before != null) _reminder = _Reminder.none;
    });
  }

  Future<void> _selectReminder(_Reminder? choice) async {
    if (choice == null) return;
    if (choice == _Reminder.custom) {
      final picked = await _pickDateTime(_customRemindAt ?? _dueAt);
      if (picked == null) return;
      setState(() {
        _customRemindAt = picked;
        _reminder = _Reminder.custom;
      });
    } else {
      setState(() => _reminder = choice);
    }
  }

  String? _problem() {
    final now = DateTime.now();
    final remindAt = _remindAt;
    final changedDue = _dueAt != widget.task?.dueAt;
    if (_dueAt != null && changedDue && _dueAt!.isBefore(now)) {
      return 'Pick a deadline in the future.';
    }
    if (remindAt != null && _dueAt != null && remindAt.isAfter(_dueAt!)) {
      return 'The reminder must be before the deadline.';
    }
    if (remindAt != null &&
        remindAt != widget.task?.remindAt &&
        remindAt.isBefore(now)) {
      return 'That reminder time has already passed.';
    }
    return null;
  }

  /// Owners and admins choose who sees progress. An existing task already
  /// says whether we are one; a new task follows the group role.
  bool _isManager({required bool listen}) {
    final known = widget.task?.canManage;
    if (known != null) return known;
    final group = listen
        ? ref.watch(groupProvider(widget.groupId))
        : ref.read(groupProvider(widget.groupId));
    return group.value?.myRole.isManager ?? false;
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    final problem = _problem();
    if (problem != null) {
      showMessage(context, problem);
      return;
    }

    setState(() => _busy = true);
    final isManager = _isManager(listen: false);
    final draft = TaskDraft(
      title: _title.text.trim(),
      description: _description.text.trim(),
      priority: _priority,
      recurrence: _recurrence,
      dueAt: _dueAt,
      remindAt: _remindAt,
      assignedTo: _assignedTo,
      showProgress: isManager ? _showProgress : null,
      // An alarm rings at the reminder time, so it needs one.
      ringAlarm: _ringAlarm && _remindAt != null,
    );
    try {
      final repository = ref.read(taskRepositoryProvider);
      if (widget.task == null) {
        await repository.create(widget.groupId, draft);
      } else {
        await repository.update(widget.task!.id, draft);
      }
      refreshTasks(ref);
      if (mounted) context.pop();
    } catch (error) {
      if (mounted) showMessage(context, friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final members =
        ref.watch(groupMembersProvider(widget.groupId)).value ?? const [];
    final assignable = [
      for (final member in members)
        if (member.role != GroupRole.viewer || member.userId == _assignedTo)
          member,
    ];
    // Keep the saved assignee selectable while the member list is loading.
    final assigneeKnown =
        _assignedTo == null || assignable.any((m) => m.userId == _assignedTo);
    final hasDeadline = _dueAt != null;

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          TextFormField(
            controller: _title,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'What needs to be done?',
              counterText: '',
            ),
            validator: (value) => (value == null || value.trim().isEmpty)
                ? 'Enter a title'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _description,
            maxLength: 2000,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Details (optional)',
              alignLabelWithHint: true,
              counterText: '',
            ),
          ),
          const SizedBox(height: 20),
          Text('Priority', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<TaskPriority>(
            segments: [
              for (final option in TaskPriority.values)
                ButtonSegment(value: option, label: Text(option.label)),
            ],
            selected: {_priority},
            onSelectionChanged: (selection) =>
                setState(() => _priority = selection.first),
          ),
          const SizedBox(height: 20),
          DropdownButtonFormField<String?>(
            key: ValueKey('assignee-$assigneeKnown-${assignable.length}'),
            initialValue: assigneeKnown ? _assignedTo : null,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Assign to',
              prefixIcon: Icon(Icons.person_rounded),
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Everyone in the group'),
              ),
              for (final member in assignable)
                DropdownMenuItem<String?>(
                  value: member.userId,
                  child: Text(
                    member.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) => setState(() => _assignedTo = value),
          ),
          const SizedBox(height: 12),
          _PickerField(
            icon: Icons.event_rounded,
            label: 'Deadline',
            value: hasDeadline ? formatWhen(_dueAt!) : 'No deadline',
            onTap: _pickDeadline,
            onClear: hasDeadline ? _clearDeadline : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<_Reminder>(
            key: ValueKey('reminder-$_reminder-$hasDeadline'),
            initialValue: _reminder,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Reminder',
              prefixIcon: const Icon(Icons.notifications_active_rounded),
              helperText: _remindAt == null
                  ? null
                  : 'Everyone is notified ${formatWhen(_remindAt!)}',
            ),
            items: [
              for (final option in _Reminder.values)
                if (hasDeadline || option.before == null)
                  DropdownMenuItem(value: option, child: Text(option.label)),
            ],
            onChanged: _selectReminder,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<TaskRecurrence>(
            key: ValueKey('repeat-$_recurrence-$hasDeadline'),
            initialValue: _recurrence,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Repeat',
              prefixIcon: const Icon(Icons.repeat_rounded),
              helperText: hasDeadline
                  ? null
                  : 'Set a deadline to repeat a task',
            ),
            items: [
              for (final option in TaskRecurrence.values)
                DropdownMenuItem(value: option, child: Text(option.label)),
            ],
            onChanged: hasDeadline
                ? (value) => setState(() => _recurrence = value!)
                : null,
          ),
          if (_remindAt != null) ...[
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              secondary: const Icon(Icons.alarm_rounded),
              title: const Text('Ring as an alarm'),
              subtitle: Text(
                _ringAlarm
                    ? 'Phones ring until someone taps Done or Snooze.'
                    : 'Phones show a normal notification.',
              ),
              value: _ringAlarm,
              onChanged: (value) => setState(() => _ringAlarm = value),
            ),
          ],
          if (_isManager(listen: true)) ...[
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              secondary: Icon(
                _showProgress ? Icons.visibility_rounded : Icons.lock_rounded,
              ),
              title: const Text('Show progress to members'),
              subtitle: Text(
                _showProgress
                    ? 'Everyone in the group sees who has finished.'
                    : 'Only the owner and admins see who has finished.',
              ),
              value: _showProgress,
              onChanged: (value) => setState(() => _showProgress = value),
            ),
          ],
          const SizedBox(height: 28),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(widget.task == null ? 'Create task' : 'Save changes'),
          ),
        ],
      ),
    );
  }
}

/// A read-only field that opens a picker when tapped.
class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          suffixIcon: onClear == null
              ? const Icon(Icons.chevron_right_rounded)
              : IconButton(
                  tooltip: 'Remove ${label.toLowerCase()}',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: onClear,
                ),
        ),
        child: Text(value),
      ),
    );
  }
}
