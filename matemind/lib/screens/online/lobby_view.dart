import 'dart:async';

import 'package:flutter/material.dart';

import '../../online/online_api.dart';
import '../../online/online_models.dart';
import '../../theme/app_theme.dart';
import '../../ui/art.dart';
import '../../ui/kit.dart';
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
      builder: (_) => const _TextDialog(
        title: 'Add a friend',
        label: 'Their username',
        action: 'Send request',
        icon: Icons.alternate_email_rounded,
      ),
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
    final remove = await confirmDialog(
      context,
      title: 'Remove ${friend.username}?',
      message: 'You can add each other again later.',
      action: 'Remove',
      danger: true,
    );
    if (remove) await _run(() => _api.removeFriend(friend.id));
  }

  // ---- Account menu ----

  Future<void> _changeUsername() async {
    final current = _profiles[_me]?.username ?? '';
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _TextDialog(
        title: 'Change username',
        label: 'Username',
        helper: '3–20 letters, numbers or _',
        action: 'Save',
        initial: current,
        maxLength: 20,
      ),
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
    final sure = await confirmDialog(
      context,
      title: 'Delete your account?',
      message:
          'Your username, rating, friends and online games are deleted for good. '
          'Games saved on this phone stay.',
      action: 'Delete',
      danger: true,
    );
    if (!sure || !mounted) return;
    final push = OnlineScope.pushOf(context);
    await push?.unregister();
    await _run(_api.deleteAccount);
  }

  @override
  Widget build(BuildContext context) {
    final games = _games;
    final friendships = _friendships;
    final loading = games == null || friendships == null;

    return GameScaffold(
      title: 'Play Online',
      glow: AppColors.online,
      actions: [
        PopupMenuButton<String>(
          tooltip: 'Account',
          color: AppColors.surfaceHigh,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          onSelected: (choice) => switch (choice) {
            'name' => _changeUsername(),
            'out' => _signOut(),
            _ => _deleteAccount(),
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'name', child: Text('Change username')),
            PopupMenuItem(value: 'out', child: Text('Sign out')),
            PopupMenuItem(
              value: 'delete',
              child: Text('Delete account', style: TextStyle(color: AppColors.danger)),
            ),
          ],
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surfaceHigh,
              border: Border.all(color: AppColors.outline),
            ),
            child: const Icon(Icons.person_rounded, size: 21, color: AppColors.text),
          ),
        ),
      ],
      body: loading
          ? Center(child: _offline ? const _Offline() : const CircularProgressIndicator())
          : _content(games, friendships),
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
      final online = (_profiles[b]?.isOnline ?? false ? 1 : 0) - (_profiles[a]?.isOnline ?? false ? 1 : 0);
      return online != 0 ? online : _name(a).toLowerCase().compareTo(_name(b).toLowerCase());
    });

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        if (_offline) const _Offline(compact: true),
        _ProfileCard(profile: _profiles[_me]),
        const SizedBox(height: 14),
        GameButton(
          color: AppColors.online,
          onPressed: friends.isEmpty ? _addFriend : () => _pickFriendToChallenge(friends),
          icon: friends.isEmpty ? Icons.person_add_alt_1_rounded : Icons.bolt_rounded,
          label: friends.isEmpty ? 'Add your first friend' : 'Challenge a friend',
        ),
        if (incoming.isNotEmpty) ...[
          const _Section('Challenges for you'),
          for (final g in incoming)
            _Row(
              leading: UserPortrait(name: _name(g.createdBy)),
              title: _name(g.createdBy),
              subtitle: 'Challenges you · ${g.clockLabel} · you play ${g.sideOf(_me).label}',
              accent: AppColors.gold,
              onTap: () => _openGame(g.id),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GameIconButton(
                    tooltip: 'Decline',
                    icon: Icons.close_rounded,
                    size: 36,
                    onPressed: () => _run(() => _api.answerChallenge(g.id, accept: false)),
                  ),
                  const SizedBox(width: 8),
                  _SmallButton(
                    label: 'Play',
                    onPressed: () async {
                      await _run(() => _api.answerChallenge(g.id, accept: true));
                      if (mounted) _openGame(g.id);
                    },
                  ),
                ],
              ),
            ),
        ],
        if (active.isNotEmpty) ...[
          const _Section('Your games'),
          for (final g in active)
            _Row(
              leading: UserPortrait(name: _name(g.opponentOf(_me)), ring: _myMove(g) ? AppColors.gold : null),
              title: 'vs ${_name(g.opponentOf(_me))}',
              subtitle: '${g.clockLabel} · move ${g.ply ~/ 2 + 1}',
              accent: _myMove(g) ? AppColors.gold : null,
              onTap: () => _openGame(g.id),
              trailing: Tag(
                _myMove(g) ? 'Your move' : 'Their move',
                color: _myMove(g) ? AppColors.gold : AppColors.textMuted,
                filled: _myMove(g),
              ),
            ),
        ],
        if (outgoing.isNotEmpty) ...[
          const _Section('Waiting for an answer'),
          for (final g in outgoing)
            _Row(
              leading: UserPortrait(name: _name(g.opponentOf(_me))),
              title: 'You challenged ${_name(g.opponentOf(_me))}',
              subtitle: '${g.clockLabel} · you play ${g.sideOf(_me).label}',
              onTap: () => _openGame(g.id),
              trailing: _SmallButton(
                label: 'Cancel',
                style: GameButtonStyle.secondary,
                onPressed: () => _run(() => _api.cancelChallenge(g.id)),
              ),
            ),
        ],
        _Section(
          'Friends',
          trailing: GestureDetector(
            onTap: _addFriend,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.person_add_alt_1_rounded, size: 16, color: AppColors.online),
                const SizedBox(width: 4),
                Text('ADD', style: AppText.eyebrow.copyWith(color: AppColors.online)),
              ],
            ),
          ),
        ),
        for (final id in requests)
          _Row(
            leading: UserPortrait(name: _name(id)),
            title: _name(id),
            subtitle: 'Wants to be friends · ${_profiles[id]?.rating ?? '…'}',
            accent: AppColors.online,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GameIconButton(
                  tooltip: 'Decline',
                  icon: Icons.close_rounded,
                  size: 36,
                  onPressed: () => _run(() => _api.answerFriend(id, accept: false)),
                ),
                const SizedBox(width: 8),
                _SmallButton(
                  label: 'Accept',
                  color: AppColors.online,
                  onPressed: () => _run(() => _api.answerFriend(id, accept: true)),
                ),
              ],
            ),
          ),
        for (final id in friends)
          _Row(
            leading: _Presence(
              online: _profiles[id]?.isOnline ?? false,
              child: UserPortrait(name: _name(id)),
            ),
            title: _name(id),
            subtitle: (_profiles[id]?.isOnline ?? false)
                ? 'Online · ${_profiles[id]?.rating ?? ''}'
                : 'Rating ${_profiles[id]?.rating ?? '…'}',
            onLongPress: _profiles[id] == null ? null : () => _friendMenu(_profiles[id]!),
            trailing: _SmallButton(
              label: 'Challenge',
              style: GameButtonStyle.secondary,
              onPressed: _profiles[id] == null ? null : () => _challenge(_profiles[id]!),
            ),
          ),
        for (final id in sent)
          _Row(
            leading: UserPortrait(name: _name(id)),
            title: _name(id),
            subtitle: 'Friend request sent',
            trailing: _SmallButton(
              label: 'Cancel',
              style: GameButtonStyle.secondary,
              onPressed: () => _run(() => _api.removeFriend(id)),
            ),
          ),
        if (friends.isEmpty && requests.isEmpty && sent.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Add friends by their username. Tell them yours (above) so they can add you too.',
              style: AppText.body,
            ),
          ),
        if (recent.isNotEmpty) ...[
          const _Section('Recent games'),
          for (final g in recent) _resultTile(g),
        ],
      ],
    );
  }

  bool _myMove(OnlineGame g) => g.status == OnlineStatus.active && g.turn == g.sideOf(_me);

  Widget _resultTile(OnlineGame g) {
    final outcome = g.outcome;
    final mySide = g.sideOf(_me);
    final change = g.ratingChangeFor(_me);
    final String verdict;
    final String mark;
    final Color color;
    if (outcome == null || outcome.isDraw) {
      verdict = 'Draw';
      mark = '½';
      color = AppColors.textMuted;
    } else if (outcome.winner == mySide) {
      verdict = 'Won';
      mark = 'W';
      color = AppColors.success;
    } else {
      verdict = 'Lost';
      mark = 'L';
      color = AppColors.danger;
    }
    return _Row(
      leading: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(13)),
        child: Text(mark, style: AppText.display(20, color: color, weight: FontWeight.w900)),
      ),
      title: '$verdict vs ${_name(g.opponentOf(_me))}',
      subtitle: outcome?.reason.label ?? '',
      onTap: () => _openGame(g.id),
      trailing: change == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(
                change >= 0 ? '+$change' : '$change',
                style: AppText.numbers(15, color: change >= 0 ? AppColors.success : AppColors.danger),
              ),
            ),
    );
  }

  Future<void> _pickFriendToChallenge(List<String> friends) async {
    final picked = await showModalBottomSheet<PlayerProfile>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 14, left: 4),
              child: Text('Who do you want to play?', style: AppText.display(22)),
            ),
            for (final id in friends)
              if (_profiles[id] case final profile?)
                _Row(
                  leading: _Presence(online: profile.isOnline, child: UserPortrait(name: profile.username)),
                  title: profile.username,
                  subtitle: profile.isOnline ? 'Online · ${profile.rating}' : 'Rating ${profile.rating}',
                  onTap: () => Navigator.of(context).pop(profile),
                  trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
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
    return Panel(
      padding: const EdgeInsets.all(18),
      radius: 24,
      gradient: LinearGradient(
        colors: [Color.lerp(AppColors.online, AppColors.surface, 0.72)!, AppColors.surface],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        stops: const [0, 0.7],
      ),
      child: Column(
        children: [
          Row(
            children: [
              UserPortrait(name: p?.username ?? '?', size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p?.username ?? '…',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.display(24),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      p == null || p.games > 0 ? 'Your online rating' : 'Play a game to start your rating',
                      style: AppText.body.copyWith(fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${p?.rating ?? '…'}', style: AppText.display(32, color: AppColors.online, weight: FontWeight.w900)),
                  Text('RATING', style: AppText.eyebrow.copyWith(fontSize: 10)),
                ],
              ),
            ],
          ),
          if (p != null && p.games > 0) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                _Stat(label: 'Won', value: p.wins, color: AppColors.success),
                _Stat(label: 'Lost', value: p.losses, color: AppColors.danger),
                _Stat(label: 'Drawn', value: p.draws, color: AppColors.textMuted),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(12)),
        child: Column(
          children: [
            Text('$value', style: AppText.numbers(18, color: color)),
            Text(label.toUpperCase(), style: AppText.eyebrow.copyWith(fontSize: 9.5)),
          ],
        ),
      ),
    );
  }
}

/// A green dot on a portrait when the friend is online now.
class _Presence extends StatelessWidget {
  const _Presence({required this.online, required this.child});

  final bool online;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (online)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: AppColors.success,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.surface, width: 2.5),
              ),
            ),
          ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text, {this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Eyebrow(text, trailing: trailing),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.label, required this.onPressed, this.style = GameButtonStyle.primary, this.color});

  final String label;
  final VoidCallback? onPressed;
  final GameButtonStyle style;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return GameButton(label: label, onPressed: onPressed, style: style, color: color, height: 38, expand: false);
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.leading,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.accent,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// A colour strip on the left for rows that need you.
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final strip = accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Panel(
          onTap: onTap,
          radius: 18,
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                if (strip != null)
                  Positioned(left: 0, top: 0, bottom: 0, width: 3, child: ColoredBox(color: strip)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                  child: Row(
                    children: [
                      leading,
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.title.copyWith(fontSize: 15)),
                            if (subtitle.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.body.copyWith(fontSize: 12.5),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (trailing case final trailing?) ...[const SizedBox(width: 8), trailing],
                    ],
                  ),
                ),
              ],
            ),
          ),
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
      children: [
        const Icon(Icons.wifi_off_rounded, color: AppColors.textMuted, size: 20),
        const SizedBox(width: 8),
        Flexible(child: Text('No connection. Trying again…', style: AppText.body)),
      ],
    );
    return compact ? Padding(padding: const EdgeInsets.only(bottom: 10), child: row) : row;
  }
}

/// A dialog with one text field. Returns the text, or null on Cancel.
class _TextDialog extends StatefulWidget {
  const _TextDialog({
    required this.title,
    required this.label,
    required this.action,
    this.helper,
    this.initial = '',
    this.maxLength,
    this.icon,
  });

  final String title;
  final String label;
  final String action;
  final String? helper;
  final String initial;
  final int? maxLength;
  final IconData? icon;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GameDialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title, style: AppText.display(24)),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            autocorrect: false,
            maxLength: widget.maxLength,
            textInputAction: TextInputAction.done,
            onSubmitted: (v) => Navigator.of(context).pop(v),
            decoration: InputDecoration(
              labelText: widget.label,
              helperText: widget.helper,
              prefixIcon: widget.icon == null ? null : Icon(widget.icon),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: GameButton(
                  label: 'Cancel',
                  style: GameButtonStyle.secondary,
                  height: 48,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GameButton(
                  label: widget.action,
                  color: AppColors.online,
                  height: 48,
                  onPressed: () => Navigator.of(context).pop(_controller.text),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
