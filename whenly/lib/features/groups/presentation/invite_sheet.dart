import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/utils/feedback.dart';
import '../data/group_repository.dart';

void showInviteSheet(BuildContext context, String groupId) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _InviteSheet(groupId: groupId),
  );
}

class _InviteSheet extends ConsumerStatefulWidget {
  const _InviteSheet({required this.groupId});

  final String groupId;

  @override
  ConsumerState<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<_InviteSheet> {
  late Future<String> _code;

  @override
  void initState() {
    super.initState();
    _code = ref.read(groupRepositoryProvider).inviteCode(widget.groupId);
  }

  Future<void> _reset() async {
    final confirmed = await confirmAction(
      context,
      title: 'Reset invite code?',
      message:
          'The old code will stop working. '
          'People already in the group are not affected.',
      confirmLabel: 'Reset',
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _code = ref
          .read(groupRepositoryProvider)
          .regenerateInviteCode(widget.groupId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: FutureBuilder<String>(
          future: _code,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Text(friendlyError(snapshot.error!)),
              );
            }
            final code = snapshot.data;
            if (code == null ||
                snapshot.connectionState != ConnectionState.done) {
              return const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Invite people', style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Anyone with this code can join the group.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                // QR codes need dark-on-light to scan reliably in any theme.
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: QrImageView(data: code, size: 180),
                ),
                const SizedBox(height: 16),
                SelectableText(
                  code,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontFamily: 'monospace',
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (context.mounted) {
                      showMessage(context, 'Invite code copied');
                    }
                  },
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy code'),
                ),
                TextButton(onPressed: _reset, child: const Text('Reset code')),
              ],
            );
          },
        ),
      ),
    );
  }
}
