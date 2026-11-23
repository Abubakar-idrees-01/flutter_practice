import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/feedback.dart';
import '../../../core/widgets/art3d.dart';

/// Ban lengths staff can choose. Null is permanent.
const banLengths = <int?>[1, 3, 7, 30, null];

String banLengthLabel(int? days) => switch (days) {
  null => 'Forever',
  1 => '1 day',
  _ => '$days days',
};

/// "until Mon 30 Nov" or "forever".
String banEndLabel(DateTime? until) {
  if (until == null) return 'forever';
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return 'until ${until.day} ${months[until.month - 1]} ${until.year}';
}

/// What staff typed into [showStaffDialog].
class StaffDialogResult {
  const StaffDialogResult({required this.text, this.banDays});

  final String text;
  final int? banDays;
}

/// A dialog for warnings, bans and deletions: an optional ban length picker
/// and a text box. Returns null when cancelled.
Future<StaffDialogResult?> showStaffDialog(
  BuildContext context, {
  required String title,
  required String intro,
  required String confirmLabel,
  required String textLabel,
  bool textRequired = false,
  String? banQuestion,
  int? initialBanDays = 7,
  bool destructive = true,
}) {
  return showDialog<StaffDialogResult>(
    context: context,
    builder: (_) => _StaffDialog(
      title: title,
      intro: intro,
      confirmLabel: confirmLabel,
      textLabel: textLabel,
      textRequired: textRequired,
      banQuestion: banQuestion,
      initialBanDays: initialBanDays,
      destructive: destructive,
    ),
  );
}

class _StaffDialog extends StatefulWidget {
  const _StaffDialog({
    required this.title,
    required this.intro,
    required this.confirmLabel,
    required this.textLabel,
    required this.textRequired,
    required this.banQuestion,
    required this.initialBanDays,
    required this.destructive,
  });

  final String title;
  final String intro;
  final String confirmLabel;
  final String textLabel;
  final bool textRequired;
  final String? banQuestion;
  final int? initialBanDays;
  final bool destructive;

  @override
  State<_StaffDialog> createState() => _StaffDialogState();
}

class _StaffDialogState extends State<_StaffDialog> {
  final _text = TextEditingController();
  late int? _days = widget.initialBanDays;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _ready => !widget.textRequired || _text.text.trim().length >= 3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.intro),
            if (widget.banQuestion != null) ...[
              const SizedBox(height: 16),
              Text(widget.banQuestion!, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final days in banLengths)
                    ChoiceChip(
                      label: Text(banLengthLabel(days)),
                      selected: _days == days,
                      onSelected: (_) => setState(() => _days = days),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _text,
              maxLength: 300,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: widget.textLabel,
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          style: widget.destructive
              ? TextButton.styleFrom(foregroundColor: theme.colorScheme.error)
              : null,
          onPressed: _ready
              ? () => Navigator.pop(
                  context,
                  StaffDialogResult(text: _text.text.trim(), banDays: _days),
                )
              : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Runs a staff action, shows [done] or the error, and refreshes the lists.
Future<bool> runStaffAction(
  BuildContext context,
  Future<void> Function() action, {
  required String done,
  required VoidCallback refresh,
}) async {
  try {
    await action();
  } catch (error) {
    if (context.mounted) showMessage(context, friendlyError(error));
    return false;
  }
  refresh();
  if (context.mounted) showMessage(context, done);
  return true;
}

/// A small rounded label.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color, this.icon});

  final String text;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = this.color ?? theme.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// A search box that reports what was typed after a short pause.
class AdminSearchField extends StatefulWidget {
  const AdminSearchField({
    super.key,
    required this.hint,
    required this.onChanged,
  });

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  State<AdminSearchField> createState() => _AdminSearchFieldState();
}

class _AdminSearchFieldState extends State<AdminSearchField> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: widget.hint,
        prefixIcon: const Icon(Icons.search_rounded),
      ),
      onChanged: (value) {
        _debounce?.cancel();
        _debounce = Timer(
          const Duration(milliseconds: 400),
          () => widget.onChanged(value.trim()),
        );
      },
      onSubmitted: (value) {
        _debounce?.cancel();
        widget.onChanged(value.trim());
      },
    );
  }
}

/// Loading, error and empty states around a pull-to-refresh list.
class AdminAsyncList<T> extends StatelessWidget {
  const AdminAsyncList({
    super.key,
    required this.value,
    required this.onRefresh,
    required this.emptyTitle,
    required this.itemBuilder,
    this.header = const [],
    this.emptyArt = Art.sparkles,
    this.emptyMessage,
  });

  final AsyncValue<List<T>> value;
  final Future<void> Function() onRefresh;
  final String emptyTitle;
  final String? emptyMessage;
  final Art emptyArt;
  final List<Widget> header;
  final Widget Function(T item) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final List<Widget> body = value.when(
      loading: () => const [
        Padding(
          padding: EdgeInsets.only(top: 48),
          child: Center(child: CircularProgressIndicator()),
        ),
      ],
      error: (error, _) => [
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: EmptyState(
            art: Art.lock,
            title: 'Could not load this',
            message: friendlyError(error),
          ),
        ),
      ],
      data: (items) => items.isEmpty
          ? [
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: EmptyState(
                  art: emptyArt,
                  title: emptyTitle,
                  message: emptyMessage,
                ),
              ),
            ]
          : [
              for (final item in items) ...[
                itemBuilder(item),
                const SizedBox(height: 12),
              ],
            ],
    );

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [...header, ...body],
      ),
    );
  }
}
