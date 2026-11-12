import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/feedback.dart';
import '../../../core/widgets/app_background.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';
import 'group_widgets.dart';

class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _password = TextEditingController();
  GroupVisibility _visibility = GroupVisibility.private;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final id = await ref
          .read(groupRepositoryProvider)
          .create(
            name: _name.text.trim(),
            description: _description.text.trim(),
            visibility: _visibility,
            password: _visibility == GroupVisibility.private
                ? _password.text
                : null,
          );
      ref.invalidate(myGroupsProvider);
      if (mounted) context.pushReplacement('/groups/$id');
    } catch (error) {
      if (mounted) showMessage(context, friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppScaffold(
      appBar: AppBar(title: const Text('Create a group')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              maxLength: 60,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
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
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                alignLabelWithHint: true,
              ),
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
                decoration: const InputDecoration(
                  labelText: 'Group password',
                  helperText: 'At least 6 characters. Share it with members.',
                ),
                validator: (value) => (value == null || value.length < 6)
                    ? 'Use at least 6 characters'
                    : null,
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Create group'),
            ),
          ],
        ),
      ),
    );
  }
}
