import 'dart:async';

import 'package:flutter/material.dart';

import '../../online/online_api.dart';
import '../../online/online_models.dart';
import '../../theme/app_theme.dart';
import 'challenge_sheet.dart';
import 'online_game_screen.dart';

/// The online home: your rating, challenges, games in progress, friends
/// and recent results. Everything updates live.
class LobbyView extends StatefulWidget {
  const LobbyView({super.key, required this.api});

  final OnlineApi api;

  @override
  State<LobbyView> createState() => _LobbyViewState();
}

class _LobbyViewState extends State<LobbyView> {
  List<OnlineGame>? _games;
  List<Friendship>? _friendships;
  final Map<String, PlayerProfile> _profiles = {};
  StreamSubscription<List<OnlineGame>>? _gamesSub;
  StreamSubscription<List<Friendship>>? _friendsSub;
  Timer? _presence;
  bool _offline = false;

  OnlineApi get _api => widget.api;
  String get _me => _api.userId ?? '';

  @override
  void initState() {
    super.initState();
    _subscribe();
    _api.touchPresence();
    // Keep "online" dots fresh both ways.
    _presence = Timer.periodic(const Duration(seconds: 60), (_) {
      _api.touchPresence();
      _loadProfiles(_profiles.keys, force: true);
    });
  }

  void _subscribe() {
    _gamesSub?.cancel();
    _friendsSub?.cancel();
    _gamesSub = _api.myGames().listen((games) {
      if (!mounted) return;
      setState(() {
        _games = games;
        _offline = false;
      });
      // Ratings change when games finish, so always refresh yours.
      _loadProfiles({
        _me,
        for (final g in games) g.opponentOf(_me),
      }, force: true);
    }, onError: (_) => _lostConnection());
    _friendsSub = _api.friendships().listen((list) {
      if (!mounted) return;
      setState(() {
        _friendships = list;
        _offline = false;
      });
      _loadProfiles({for (final f in list) f.otherThan(_me)});
    }, onError: (_) => _lostConnection());
  }

  void _lostConnection() {
    if (!mounted) return;
    setState(() => _offline = true);
    Timer(const Duration(seconds: 4), () {
      if (mounted && _offline) _subscribe();
    });
  }

  Future<void> _loadProfiles(Iterable<String> ids, {bool force = false}) async {
    final wanted = ids
        .where((id) => id.isNotEmpty && (force || !_profiles.containsKey(id)))
        .toSet();
    if (wanted.isEmpty) return;
    try {
      final found = await _api.profiles(wanted);
      if (mounted) setState(() => _profiles.addAll(found));
    } on OnlineException {
      // Names fill in on the next update.
    }
  }

  @override
  void dispose() {
    _gamesSub?.cancel();
    _friendsSub?.cancel();
    _presence?.cancel();
    super.dispose();
  }

  String _name(String id) => _profiles[id]?.username ?? '…';

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on OnlineException catch (error) {
      if (mounted) _toast(error.message);
    }
  }

  void _openGame(String id) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OnlineGameScreen(api: _api, gameId: id),
      ),
    );
  }

  Future<void> _challenge(PlayerProfile friend) async {
    final id = await showChallengeSheet(context, api: _api, friend: friend);
    if (id != null && mounted) _openGame(id);
  }

  Future<void> _addFriend() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _AddFriendDialog(),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    await _run(() async {
      final answer = await _api.addFriend(name);
      final who = name.trim();
      _toast(switch (answer) {
        'sent' => 'Friend request sent to $who.',
        'accepted' => 'You and $who are now friends!',
        'pending' => 'You already asked $who. Waiting for them.',
        'already' => '$who is already your friend.',
        'self' => 'That is you!',
        'too_many' => 'Too many requests waiting. Try again later.',
        _ => 'No player is called “$who”.',
      });
    });
  }

  Future<void> _friendMenu(PlayerProfile friend) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${friend.username}?'),
        content: const Text('You can add each other again later.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (remove == true) await _run(() => _api.removeFriend(friend.id));
  }

  // ---- Account menu ----

  Future<void> _changeUsername() async {
    final current = _profiles[_me]?.username ?? '';
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _UsernameDialog(initial: current),
    );
    if (name == null || name.trim() == current || !mounted) return;
    await _run(() async {
      final answer = await _api.setUsername(name);
      _toast(switch (answer) {
        'ok' => 'You are now ${name.trim()}.',
        'taken' => '“${name.trim()}” is taken.',
        _ => 'Usernames are 3–20 letters, numbers or _.',
      });
      await _loadProfiles({_me}, force: true);
    });
  }

  Future<void> _signOut() async {
    final push = OnlineScope.pushOf(context);
    await push?.unregister();
    await _run(_api.signOut);
  }

  Future<void> _deleteAccount() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded, color: AppColors.danger),
        title: const Text('Delete your account?'),
        content: const Text(
          'Your username, rating, friends and online games are deleted for good. '
          'Games saved on this phone stay.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    final push = OnlineScope.pushOf(context);
    await push?.unregister();
    await _run(_api.deleteAccount);
  }

  @override
  Widget build(BuildContext context) {
    final games = _games;
    final friendships = _friendships;
    final loading = games == null || friendships == null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Play Online'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Account',
            icon: const Icon(Icons.account_circle_outlined),
            onSelected: (choice) => switch (choice) {
              'name' => _changeUsername(),
              'out' => _signOut(),
              _ => _deleteAccount(),
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'name', child: Text('Change username')),
              PopupMenuItem(value: 'out', child: Text('Sign out')),
              PopupMenuItem(value: 'delete', child: Text('Delete account')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: loading
            ? Center(
                child: _offline
                    ? const _Offline()
                    : const CircularProgressIndicator(),
              )
            : _content(games, friendships),
      ),
    );
  }

  Widget _content(List<OnlineGame> games, List<Friendship> friendships) {
    final incoming = [
      for (final g in games)
        if (g.status == OnlineStatus.invited && g.createdBy != _me) g,
    ];
    final outgoing = [
      for (final g in games)
        if (g.status == OnlineStatus.invited && g.createdBy == _me) g,
    ];
    final active = [
      for (final g in games)
        if (g.status == OnlineStatus.active) g,
    ]..sort((a, b) => (_myMove(b) ? 1 : 0) - (_myMove(a) ? 1 : 0));
    final recent = [
      for (final g in games)
        if (g.status == OnlineStatus.finished) g,
    ].take(10).toList();

    final friends = [
      for (final f in friendships)
        if (f.accepted) f.otherThan(_me),
    ];
    final requests = [
      for (final f in friendships)
        if (!f.accepted && f.addressee == _me) f.requester,
    ];
    final sent = [
      for (final f in friendships)
        if (!f.accepted && f.requester == _me) f.addressee,
    ];
    friends.sort((a, b) {
      final online =
          (_profiles[b]?.isOnline ?? false ? 1 : 0) -
          (_profiles[a]?.isOnline ?? false ? 1 : 0);
      return online != 0
          ? online
          : _name(a).toLowerCase().compareTo(_name(b).toLowerCase());
    });

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (_offline) const _Offline(compact: true),
        _ProfileCard(profile: _profiles[_me]),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: friends.isEmpty
              ? _addFriend
              : () => _pickFriendToChallenge(friends),
          icon: Icon(
            friends.isEmpty
                ? Icons.person_add_alt_1_rounded
                : Icons.bolt_rounded,
          ),
          label: Text(
            friends.isEmpty ? 'Add your first friend' : 'Challenge a friend',
          ),
        ),
        if (incoming.isNotEmpty) ...[
          const _Header('Challenges for you'),
          for (final g in incoming)
            _Tile(
              icon: Icons.mail_rounded,
              iconColor: AppColors.gold,
              title: '${_name(g.createdBy)} challenges you',
              subtitle: '${g.clockLabel} · you play ${g.sideOf(_me).label}',
              onTap: () => _openGame(g.id),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Decline',
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.textMuted,
                    ),
                    onPressed: () =>
                        _run(() => _api.answerChallenge(g.id, accept: false)),
                  ),
                  FilledButton(
                    onPressed: () async {
                      await _run(
                        () => _api.answerChallenge(g.id, accept: true),
                      );
                      if (mounted) _openGame(g.id);
                    },
                    child: const Text('Play'),
                  ),
                ],
              ),
            ),
        ],
        if (active.isNotEmpty) ...[
          const _Header('Your games'),
          for (final g in active)
            _Tile(
              icon: Icons.grid_view_rounded,
              iconColor: _myMove(g) ? AppColors.gold : AppColors.textMuted,
              title: 'vs ${_name(g.opponentOf(_me))}',
              subtitle: '${g.clockLabel} · move ${g.ply ~/ 2 + 1}',
              onTap: () => _openGame(g.id),
              trailing: _Pill(
                text: _myMove(g) ? 'Your move' : 'Their move',
                color: _myMove(g) ? AppColors.gold : AppColors.textMuted,
              ),
            ),
        ],
        if (outgoing.isNotEmpty) ...[
          const _Header('Waiting for an answer'),
          for (final g in outgoing)
            _Tile(
              icon: Icons.hourglass_top_rounded,
              iconColor: AppColors.textMuted,
              title: 'You challenged ${_name(g.opponentOf(_me))}',
              subtitle: '${g.clockLabel} · you play ${g.sideOf(_me).label}',
              onTap: () => _openGame(g.id),
              trailing: TextButton(
                onPressed: () => _run(() => _api.cancelChallenge(g.id)),
                child: const Text('Cancel'),
              ),
            ),
        ],
        _Header(
          'Friends',
          action: TextButton.icon(
            onPressed: _addFriend,
            icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
            label: const Text('Add'),
          ),
        ),
        for (final id in requests)
          _Tile(
            icon: Icons.person_add_rounded,
            iconColor: AppColors.gold,
            title: '${_name(id)} wants to be friends',
            subtitle: 'Rating ${_profiles[id]?.rating ?? '…'}',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Decline',
                  icon: const Icon(
                    Icons.close_rounded,
                    color: AppColors.textMuted,
                  ),
                  onPressed: () =>
                      _run(() => _api.answerFriend(id, accept: false)),
                ),
                FilledButton(
                  onPressed: () =>
                      _run(() => _api.answerFriend(id, accept: true)),
                  child: const Text('Accept'),
                ),
              ],
            ),
          ),
        for (final id in friends)
          _Tile(
            leading: _Avatar(
              name: _name(id),
              online: _profiles[id]?.isOnline ?? false,
            ),
            title: _name(id),
            subtitle: (_profiles[id]?.isOnline ?? false)
                ? 'Online · ${_profiles[id]?.rating ?? ''}'
                : 'Rating ${_profiles[id]?.rating ?? '…'}',
            onLongPress: _profiles[id] == null
                ? null
                : () => _friendMenu(_profiles[id]!),
            trailing: OutlinedButton(
              onPressed: _profiles[id] == null
                  ? null
                  : () => _challenge(_profiles[id]!),
              child: const Text('Challenge'),
            ),
          ),
        for (final id in sent)
          _Tile(
            icon: Icons.schedule_send_rounded,
            iconColor: AppColors.textMuted,
            title: _name(id),
            subtitle: 'Friend request sent',
            trailing: TextButton(
              onPressed: () => _run(() => _api.removeFriend(id)),
              child: const Text('Cancel'),
            ),
          ),
        if (friends.isEmpty && requests.isEmpty && sent.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Add friends by their username. Tell them yours (above) so they can add you too.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 14),
            ),
          ),
        if (recent.isNotEmpty) ...[
          const _Header('Recent games'),
          for (final g in recent) _resultTile(g),
        ],
      ],
    );
  }

  bool _myMove(OnlineGame g) =>
      g.status == OnlineStatus.active && g.turn == g.sideOf(_me);

  Widget _resultTile(OnlineGame g) {
    final outcome = g.outcome;
    final mySide = g.sideOf(_me);
    final change = g.ratingChangeFor(_me);
    final String verdict;
    final Color color;
    if (outcome == null || outcome.isDraw) {
      verdict = 'Draw';
      color = AppColors.textMuted;
    } else if (outcome.winner == mySide) {
      verdict = 'Won';
      color = AppColors.success;
    } else {
      verdict = 'Lost';
      color = AppColors.danger;
    }
    return _Tile(
      icon: outcome?.isDraw ?? true
          ? Icons.handshake_rounded
          : outcome!.winner == mySide
          ? Icons.emoji_events_rounded
          : Icons.sentiment_neutral_rounded,
      iconColor: color,
      title: '$verdict vs ${_name(g.opponentOf(_me))}',
      subtitle: outcome?.reason.label ?? '',
      onTap: () => _openGame(g.id),
      trailing: change == null
          ? null
          : Text(
              change >= 0 ? '+$change' : '$change',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: change >= 0 ? AppColors.success : AppColors.danger,
              ),
            ),
    );
  }

  Future<void> _pickFriendToChallenge(List<String> friends) async {
    final picked = await showModalBottomSheet<PlayerProfile>(
      context: context,
      backgroundColor: AppColors.surfaceHigh,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Who do you want to play?',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                ),
              ),
            ),
            for (final id in friends)
              if (_profiles[id] case final profile?)
                ListTile(
                  leading: _Avatar(
                    name: profile.username,
                    online: profile.isOnline,
                  ),
                  title: Text(profile.username),
                  subtitle: Text(
                    profile.isOnline
                        ? 'Online · ${profile.rating}'
                        : 'Rating ${profile.rating}',
                  ),
                  onTap: () => Navigator.of(context).pop(profile),
                ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) await _challenge(picked);
  }
}

// ---- Small pieces ----

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile});

  final PlayerProfile? profile;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2A3240), AppColors.surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        children: [
          _Avatar(name: p?.username ?? '?', size: 54),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p?.username ?? '…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  p == null
                      ? ''
                      : p.games == 0
                      ? 'Play a game to start your rating'
                      : '${p.wins} won · ${p.losses} lost · ${p.draws} drawn',
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Column(
            children: [
              Text(
                '${p?.rating ?? '…'}',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.gold,
                ),
              ),
              const Text(
                'Rating',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.online = false, this.size = 40});

  final String name;
  final bool online;
  final double size;

  static const _colors = [
    Color(0xFF5B8DEF),
    Color(0xFFE8B04A),
    Color(0xFF6CC58A),
    Color(0xFFE5675C),
    Color(0xFFB57EDC),
    Color(0xFF4FC1C9),
  ];

  @override
  Widget build(BuildContext context) {
    final color =
        _colors[name.codeUnits.fold(0, (a, b) => a + b) % _colors.length];
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          CircleAvatar(
            radius: size / 2,
            backgroundColor: color.withValues(alpha: 0.22),
            child: Text(
              name.isEmpty ? '?' : name[0].toUpperCase(),
              style: TextStyle(
                fontSize: size * 0.42,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          if (online)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: size * 0.3,
                height: size * 0.3,
                decoration: BoxDecoration(
                  color: AppColors.success,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.ink, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text, {this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textMuted,
                letterSpacing: 0.3,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    this.icon,
    this.iconColor,
    this.leading,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
    this.onLongPress,
  });

  final IconData? icon;
  final Color? iconColor;
  final Widget? leading;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: [
                leading ??
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: (iconColor ?? AppColors.gold).withValues(
                          alpha: 0.14,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        icon,
                        color: iconColor ?? AppColors.gold,
                        size: 22,
                      ),
                    ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing case final trailing?) ...[
                  const SizedBox(width: 6),
                  trailing,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _Offline extends StatelessWidget {
  const _Offline({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: const [
        Icon(Icons.wifi_off_rounded, color: AppColors.textMuted, size: 20),
        SizedBox(width: 8),
        Flexible(
          child: Text(
            'No connection. Trying again…',
            style: TextStyle(color: AppColors.textMuted),
          ),
        ),
      ],
    );
    return compact
        ? Padding(padding: const EdgeInsets.only(bottom: 10), child: row)
        : row;
  }
}

class _AddFriendDialog extends StatefulWidget {
  const _AddFriendDialog();

  @override
  State<_AddFriendDialog> createState() => _AddFriendDialogState();
}

class _AddFriendDialogState extends State<_AddFriendDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add a friend'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        autocorrect: false,
        textInputAction: TextInputAction.done,
        onSubmitted: (v) => Navigator.of(context).pop(v),
        decoration: const InputDecoration(
          labelText: 'Their username',
          prefixIcon: Icon(Icons.alternate_email_rounded),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Send request'),
        ),
      ],
    );
  }
}

class _UsernameDialog extends StatefulWidget {
  const _UsernameDialog({required this.initial});

  final String initial;

  @override
  State<_UsernameDialog> createState() => _UsernameDialogState();
}

class _UsernameDialogState extends State<_UsernameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Change username'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        autocorrect: false,
        maxLength: 20,
        decoration: const InputDecoration(
          labelText: 'Username',
          helperText: '3–20 letters, numbers or _',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
