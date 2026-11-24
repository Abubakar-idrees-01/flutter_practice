import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'board/board_art.dart';
import 'feedback/sounds.dart';
import 'online/online_api.dart';
import 'online/push_service.dart';
import 'online/supabase_online_api.dart';
import 'screens/home_screen.dart';
import 'screens/online/online_game_screen.dart';
import 'settings/settings.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final settings = await AppSettings.load();
  Sounds.init(); // loads in the background; silent until ready
  await BoardArt.load();

  // Online play. Starting needs no network: it only loads a saved login.
  OnlineApi? online;
  PushService? push;
  try {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
    online = SupabaseOnlineApi(Supabase.instance.client);
    push = PushService(online);
    unawaited(push.init());
  } catch (error) {
    debugPrint('Online play could not start: $error');
  }
  runApp(MateMindApp(settings: settings, online: online, push: push));
}

class MateMindApp extends StatefulWidget {
  /// [settings] are the saved settings; tests leave it out to get defaults.
  /// [online] is the online server (a fake in tests, absent if not needed).
  const MateMindApp({super.key, this.settings, this.online, this.push});

  final AppSettings? settings;
  final OnlineApi? online;
  final PushService? push;

  @override
  State<MateMindApp> createState() => _MateMindAppState();
}

class _MateMindAppState extends State<MateMindApp> {
  late final AppSettings _settings = widget.settings ?? AppSettings();
  final _navigator = GlobalKey<NavigatorState>();
  final List<StreamSubscription<Object?>> _subs = [];

  @override
  void initState() {
    super.initState();
    final online = widget.online;
    final push = widget.push;
    if (online != null && push != null) {
      // A tapped notification opens its game.
      _subs.add(
        push.openedGames.listen((id) {
          if (online.userId == null) return;
          _navigator.currentState?.push(
            MaterialPageRoute<void>(
              builder: (_) => OnlineGameScreen(api: online, gameId: id),
            ),
          );
        }),
      );
      _subs.add(
        online.userChanges.listen((id) {
          if (id != null) push.register();
        }),
      );
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SettingsScope(
      settings: _settings,
      child: OnlineScope(
        api: widget.online,
        push: widget.push,
        child: MaterialApp(
          navigatorKey: _navigator,
          title: 'MateMind',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: const HomeScreen(),
        ),
      ),
    );
  }
}
