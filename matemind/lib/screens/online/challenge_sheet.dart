import 'package:flutter/material.dart';

import '../../online/online_api.dart';
import '../../online/online_models.dart';
import '../../settings/settings.dart';
import '../../theme/app_theme.dart';
import '../widgets/time_control_picker.dart';

/// Choose a colour and clock, then challenge [friend]. Returns the new
/// game's id, or null if cancelled.
Future<String?> showChallengeSheet(
  BuildContext context, {
  required OnlineApi api,
  required PlayerProfile friend,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surfaceHigh,
    showDragHandle: true,
    builder: (_) => _ChallengeSheet(api: api, friend: friend),
  );
}

class _ChallengeSheet extends StatefulWidget {
  const _ChallengeSheet({required this.api, required this.friend});

  final OnlineApi api;
  final PlayerProfile friend;

  @override
  State<_ChallengeSheet> createState() => _ChallengeSheetState();
}

class _ChallengeSheetState extends State<_ChallengeSheet> {
  String _color = 'random';
  bool _busy = false;
  String? _error;

  Future<void> _send() async {
    final settings = SettingsScope.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = await widget.api.challenge(
        opponent: widget.friend.id,
        color: _color,
        control: settings.onlineClock,
      );
      if (mounted) Navigator.of(context).pop(id);
    } on OnlineException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = SettingsScope.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: ListenableBuilder(
          listenable: settings,
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Challenge ${widget.friend.username}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Rating ${widget.friend.rating}. They get a notification to accept.',
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'You play',
                style: TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'white', label: Text('White')),
                  ButtonSegment(value: 'random', label: Text('Random')),
                  ButtonSegment(value: 'black', label: Text('Black')),
                ],
                selected: {_color},
                onSelectionChanged: (s) => setState(() => _color = s.first),
              ),
              const SizedBox(height: 16),
              const Text(
                'Clock',
                style: TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
              const SizedBox(height: 8),
              TimeControlPicker(
                value: settings.onlineClock,
                onChanged: (t) => settings.onlineClock = t,
              ),
              if (settings.onlineClock == null)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'No clock: take your time. You get a notification when it is your move.',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                  ),
                ),
              if (_error case final error?) ...[
                const SizedBox(height: 12),
                Text(error, style: const TextStyle(color: AppColors.danger)),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _busy ? null : _send,
                icon: const Icon(Icons.send_rounded, size: 18),
                label: const Text('Send challenge'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
