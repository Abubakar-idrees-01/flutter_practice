import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/feedback.dart';
import '../../../core/widgets/app_background.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';
import 'group_widgets.dart';

/// Owner-only settings. The server rejects these changes for anyone else.
class GroupSettingsScreen extends ConsumerWidget {
  const GroupSettingsScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(groupProvider(groupId)).value;
    return AppScaffold(
      appBar: AppBar(title: const Text('Group settings')),
      body: group == null
          ? const Center(child: CircularProgressIndicator())
          : _SettingsForm(group: group),
    );
  }
}

class _SettingsForm extends ConsumerStatefulWidget {
  const _SettingsForm({required this.group});

  final GroupSummary group;

  @override
  ConsumerState<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends ConsumerState<_SettingsForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.group.name);
  late final _description = TextEditingController(
    text: widget.group.description,
  );
  final _password = TextEditingController();
  late GroupVisibility _visibility = widget.group.visibility;
  late bool _membersCanCreate = widget.group.membersCanCreateTasks;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _password.dispose();
    super.dispose();
  }

  // A group that is already private keeps its password when the field is empty.
  bool get _passwordRequired =>
      _visibility == GroupVisibility.private &&
      widget.group.visibility != GroupVisibility.private;

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final repository = ref.read(groupRepositoryProvider);
    final id = widget.group.id;
    try {
      await repository.updateDetails(
        id,
        name: _name.text.trim(),
        description: _description.text.trim(),
        membersCanCreateTasks: _membersCanCreate,
      );
      final newPassword = _password.text.isEmpty ? null : _password.text;
      if (_visibility != widget.group.visibility || newPassword != null) {
        await repository.setAccess(
          id,
          visibility: _visibility,
          password: _visibility == GroupVisibility.private ? newPassword : null,
        );
      }
      ref.invalidate(myGroupsProvider);
      if (mounted) {
        showMessage(context, 'Settings saved');
        context.pop();
      }
    } catch (error) {
      if (mounted) showMessage(context, friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete "${widget.group.name}"?',
      message:
          'All tasks and members will be removed for everyone. '
          'This cannot be undone.',
      confirmLabel: 'Delete group',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(groupRepositoryProvider).delete(widget.group.id);
      ref.invalidate(myGroupsProvider);
      if (mounted) context.go('/groups');
    } catch (error) {
      if (mounted) {
        showMessage(context, friendlyError(error));
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextFormField(
            controller: _name,
            maxLength: 60,
            decoration: const InputDecoration(labelText: 'Group name'),
            validator: (value) => (value == null || value.trim().length < 2)
                ? 'Enter a group name'
                : null,
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _description,
            maxLength: 300,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Description (optional)',
              alignLabelWithHint: true,
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Members can create tasks'),
            subtitle: const Text('When off, only the owner and admins can.'),
            value: _membersCanCreate,
            onChanged: (value) => setState(() => _membersCanCreate = value),
          ),
          const SizedBox(height: 16),
          Text('Who can join?', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<GroupVisibility>(
            segments: [
              for (final option in GroupVisibility.values)
                ButtonSegment(
                  value: option,
                  icon: Icon(visibilityIcon(option)),
                  label: Text(option.label),
                ),
            ],
            selected: {_visibility},
            onSelectionChanged: (selection) =>
                setState(() => _visibility = selection.first),
          ),
          const SizedBox(height: 8),
          Text(
            _visibility.explanation,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (_visibility == GroupVisibility.private) ...[
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(
                labelText: _passwordRequired
                    ? 'Group password'
                    : 'New group password',
                helperText: _passwordRequired
                    ? 'At least 6 characters'
                    : 'Leave empty to keep the current password',
              ),
              validator: (value) {
                final password = value ?? '';
                if (password.isEmpty && !_passwordRequired) return null;
                return password.length < 6 ? 'Use at least 6 characters' : null;
              },
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: const Text('Save changes'),
          ),
          const SizedBox(height: 32),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.delete_outline, color: theme.colorScheme.error),
            title: Text(
              'Delete group',
              style: TextStyle(color: theme.colorScheme.error),
            ),
            subtitle: const Text('Removes the group for everyone.'),
            onTap: _busy ? null : _delete,
          ),
        ],
      ),
    );
  }
}
