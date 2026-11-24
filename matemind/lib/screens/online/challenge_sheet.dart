import 'package:flutter/material.dart';

import '../../online/online_api.dart';
import '../../online/online_models.dart';
import '../../settings/settings.dart';
import '../../theme/app_theme.dart';
import '../../ui/art.dart';
import '../../ui/kit.dart';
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
              Row(
                children: [
                  UserPortrait(name: widget.friend.username, size: 52),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Challenge ${widget.friend.username}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.display(24),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Rating ${widget.friend.rating}. They get a notification to accept.',
                          style: AppText.body.copyWith(fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const Eyebrow('You play'),
              PillSelector<String>(
                options: const ['white', 'random', 'black'],
                value: _color,
                label: (c) => '${c[0].toUpperCase()}${c.substring(1)}',
                onChanged: (c) => setState(() => _color = c),
              ),
              const SizedBox(height: 18),
              const Eyebrow('Clock'),
              TimeControlPicker(
                value: settings.onlineClock,
                onChanged: (t) => settings.onlineClock = t,
              ),
              if (settings.onlineClock == null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'No clock: take your time. You get a notification when it is your move.',
                    style: AppText.body.copyWith(fontSize: 13),
                  ),
                ),
              if (_error case final error?) ...[
                const SizedBox(height: 12),
                Text(error, style: AppText.body.copyWith(color: AppColors.danger, fontWeight: FontWeight.w700)),
              ],
              const SizedBox(height: 22),
              GameButton(
                label: _busy ? 'Sending…' : 'Send challenge',
                icon: Icons.bolt_rounded,
                color: AppColors.online,
                onPressed: _busy ? null : _send,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
