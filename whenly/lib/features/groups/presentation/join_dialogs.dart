import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/feedback.dart';
import '../data/group_models.dart';
import '../data/group_repository.dart';

Future<String?> _askForText(
  BuildContext context, {
  required String title,
  required String label,
  required String action,
  bool obscure = false,
}) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        obscureText: obscure,
        decoration: InputDecoration(labelText: label),
        onSubmitted: (value) => Navigator.pop(context, value.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: Text(action),
        ),
      ],
    ),
  );
}

/// Asks for an invite code and joins that group.
Future<void> joinWithInviteCode(BuildContext context, WidgetRef ref) async {
  final code = await _askForText(
    context,
    title: 'Join with invite code',
    label: 'Invite code',
    action: 'Join',
  );
  if (code == null || code.isEmpty || !context.mounted) return;
  try {
    final groupId = await ref.read(groupRepositoryProvider).joinByInvite(code);
    ref.invalidate(myGroupsProvider);
    if (context.mounted) context.push('/groups/$groupId');
  } catch (error) {
    if (context.mounted) showMessage(context, friendlyError(error));
  }
}

/// Joins a group found in search, asking for the password when it is private.
Future<void> joinFoundGroup(
  BuildContext context,
  WidgetRef ref,
  GroupSearchResult group,
) async {
  String? password;
  if (group.visibility == GroupVisibility.private) {
    password = await _askForText(
      context,
      title: 'Join "${group.name}"',
      label: 'Group password',
      action: 'Join',
      obscure: true,
    );
    if (password == null || password.isEmpty || !context.mounted) return;
  }

  try {
    final result = await ref
        .read(groupRepositoryProvider)
        .join(group.id, password: password);
    if (!context.mounted) return;
    switch (result) {
      case JoinResult.joined || JoinResult.alreadyMember:
        ref.invalidate(myGroupsProvider);
        context.pushReplacement('/groups/${group.id}');
      case JoinResult.wrongPassword:
        showMessage(context, 'Wrong password. Try again.');
      case JoinResult.tooManyAttempts:
        showMessage(
          context,
          'Too many wrong tries. Wait 15 minutes and try again.',
        );
      case JoinResult.notFound:
        showMessage(context, 'This group is no longer available.');
    }
  } catch (error) {
    if (context.mounted) showMessage(context, friendlyError(error));
  }
}
