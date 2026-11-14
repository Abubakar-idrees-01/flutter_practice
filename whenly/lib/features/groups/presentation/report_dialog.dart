import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/feedback.dart';
import '../data/group_repository.dart';

const _reasons = [
  'Spam or advertising',
  'Harassment or hate',
  'Inappropriate content',
  'Scam or fraud',
  'Something else',
];

/// Lets the user report a group, or one of its members when [userId] is set.
/// Reports go to the Whenly moderators, not to the group.
Future<void> showReportDialog(
  BuildContext context,
  WidgetRef ref, {
  required String groupId,
  required String subject,
  String? userId,
}) async {
  final reason = await showDialog<String>(
    context: context,
    builder: (_) => _ReportDialog(subject: subject),
  );
  if (reason == null || !context.mounted) return;
  try {
    await ref
        .read(groupRepositoryProvider)
        .report(groupId, reason, userId: userId);
    if (context.mounted) {
      showMessage(context, 'Thank you. Our team will review this report.');
    }
  } catch (error) {
    if (context.mounted) showMessage(context, friendlyError(error));
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog({required this.subject});

  final String subject;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _details = TextEditingController();
  String _reason = _reasons.first;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  void _submit() {
    final details = _details.text.trim();
    Navigator.pop(context, details.isEmpty ? _reason : '$_reason: $details');
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Report ${widget.subject}'),
      contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
      content: SingleChildScrollView(
        child: RadioGroup<String>(
          groupValue: _reason,
          onChanged: (value) => setState(() => _reason = value ?? _reason),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final reason in _reasons)
                RadioListTile<String>(
                  dense: true,
                  value: reason,
                  title: Text(reason),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: TextField(
                  controller: _details,
                  maxLength: 300,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'More details (optional)',
                    alignLabelWithHint: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          onPressed: _submit,
          child: const Text('Report'),
        ),
      ],
    );
  }
}
