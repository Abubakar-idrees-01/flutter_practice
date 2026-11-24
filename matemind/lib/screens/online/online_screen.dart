import 'dart:async';

import 'package:flutter/material.dart';

import '../../online/online_api.dart';
import '../../online/online_models.dart';
import '../../game/chess_game.dart';
import '../../theme/app_theme.dart';
import '../../ui/art.dart';
import '../../ui/kit.dart';
import 'lobby_view.dart';

/// "Play Online": the sign-in form, or the lobby once signed in.
class OnlineScreen extends StatefulWidget {
  const OnlineScreen({super.key});

  @override
  State<OnlineScreen> createState() => _OnlineScreenState();
}

class _OnlineScreenState extends State<OnlineScreen> {
  OnlineApi? _api;
  StreamSubscription<String?>? _sub;
  String? _userId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final api = OnlineScope.of(context);
    if (api == _api) return;
    _api = api;
    _userId = api?.userId;
    _sub?.cancel();
    _sub = api?.userChanges.listen((id) {
      if (mounted && id != _userId) setState(() => _userId = id);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final api = _api;
    if (api == null) {
      return GameScaffold(
        title: 'Play Online',
        glow: AppColors.online,
        body: Center(child: Text('Online play is not available.', style: AppText.body)),
      );
    }
    if (_userId == null) {
      return GameScaffold(
        glow: AppColors.online,
        body: AuthForm(
          api: api,
          onSignedIn: () {
            OnlineScope.pushOf(context)?.register();
            setState(() => _userId = api.userId);
          },
        ),
      );
    }
    return LobbyView(key: ValueKey(_userId), api: api);
  }
}

/// Sign in, or create an account with a username.
class AuthForm extends StatefulWidget {
  const AuthForm({super.key, required this.api, required this.onSignedIn});

  final OnlineApi api;
  final VoidCallback onSignedIn;

  @override
  State<AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends State<AuthForm> {
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _creating = true;
  bool _busy = false;
  bool _hidePassword = true;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  static final _namePattern = RegExp(r'^[A-Za-z0-9_]{3,20}$');

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final name = _username.text.trim();
    final email = _email.text.trim();
    final password = _password.text;
    String? problem;
    if (_creating && !_namePattern.hasMatch(name)) {
      problem = 'Usernames are 3–20 letters, numbers or _.';
    } else if (!email.contains('@') || !email.contains('.')) {
      problem = 'Please enter your email address.';
    } else if (password.length < 6) {
      problem = 'Passwords need at least 6 characters.';
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      if (_creating) {
        if (!await widget.api.usernameAvailable(name)) {
          setState(() {
            _busy = false;
            _error = '“$name” is taken. Try another username.';
          });
          return;
        }
        final signedIn = await widget.api.signUp(
          email: email,
          password: password,
          username: name,
        );
        if (!signedIn) {
          setState(() {
            _busy = false;
            _creating = false;
            _info =
                'Almost there! We sent an email to $email. Tap the link in it, then sign in here.';
          });
          return;
        }
      } else {
        await widget.api.signIn(email: email, password: password);
      }
      if (mounted) widget.onSignedIn();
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        // Two kings facing each other across the world.
        SizedBox(
          height: 150,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.online.withValues(alpha: 0.25), width: 1.5),
                  gradient: RadialGradient(
                    colors: [AppColors.online.withValues(alpha: 0.18), AppColors.online.withValues(alpha: 0)],
                  ),
                ),
              ),
              const Positioned(left: 70, child: PieceArt(kind: PieceKind.king, size: 104, glow: AppColors.online)),
              const Positioned(right: 70, child: PieceArt(kind: PieceKind.king, size: 104, side: Side.black)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text('Play friends anywhere', textAlign: TextAlign.center, style: AppText.display(28)),
        const SizedBox(height: 8),
        Text(
          'Add friends by username, challenge them, and play live with clocks, reactions and ratings.',
          textAlign: TextAlign.center,
          style: AppText.body.copyWith(fontSize: 14.5),
        ),
        const SizedBox(height: 24),
        PillSelector<bool>(
          options: const [true, false],
          value: _creating,
          label: (v) => v ? 'Create account' : 'Sign in',
          onChanged: (v) => setState(() {
            _creating = v;
            _error = null;
          }),
        ),
        const SizedBox(height: 18),
        if (_creating) ...[
          TextField(
            controller: _username,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            maxLength: 20,
            decoration: const InputDecoration(
              labelText: 'Username',
              helperText: 'Friends find you by this name',
              prefixIcon: Icon(Icons.person_outline_rounded),
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Email',
            prefixIcon: Icon(Icons.mail_outline_rounded),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          obscureText: _hidePassword,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            suffixIcon: IconButton(
              tooltip: _hidePassword ? 'Show password' : 'Hide password',
              icon: Icon(
                _hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              ),
              onPressed: () => setState(() => _hidePassword = !_hidePassword),
            ),
          ),
        ),
        if (_error case final error?) ...[
          const SizedBox(height: 14),
          _Notice(text: error, color: AppColors.danger, icon: Icons.error_outline_rounded),
        ],
        if (_info case final info?) ...[
          const SizedBox(height: 14),
          _Notice(text: info, color: AppColors.success, icon: Icons.mark_email_read_outlined),
        ],
        const SizedBox(height: 22),
        GameButton(
          label: _busy ? 'Please wait…' : (_creating ? 'Create account' : 'Sign in'),
          color: AppColors.online,
          onPressed: _busy ? null : _submit,
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, required this.color, required this.icon});

  final String text;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppText.body.copyWith(color: color, fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}
