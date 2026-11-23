import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/feedback.dart';
import '../../admin/data/report_category.dart';
import '../data/group_repository.dart';

/// Lets the user report a group, or one of its members when [userId] is set.
/// Reports go to the Whenly moderators, not to the group.
Future<void> showReportDialog(
  BuildContext context,
  WidgetRef ref, {
  required String groupId,
  required String subject,
  String? userId,
}) async {
  final result = await showDialog<(ReportCategory, String)>(
    context: context,
    builder: (_) => _ReportDialog(subject: subject),
  );
  if (result == null || !context.mounted) return;
  final (category, reason) = result;
  try {
    await ref
        .read(groupRepositoryProvider)
        .report(groupId, reason, category: category.code, userId: userId);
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
  ReportCategory _category = ReportCategory.spam;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  void _submit() {
    final details = _details.text.trim();
    final label = _category.label;
    Navigator.pop(context, (
      _category,
      details.isEmpty ? label : '$label: $details',
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Report ${widget.subject}'),
      contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
      content: SingleChildScrollView(
        child: RadioGroup<ReportCategory>(
          groupValue: _category,
          onChanged: (value) => setState(() => _category = value ?? _category),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final category in ReportCategory.values)
                RadioListTile<ReportCategory>(
                  dense: true,
                  value: category,
                  title: Text(category.label),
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
