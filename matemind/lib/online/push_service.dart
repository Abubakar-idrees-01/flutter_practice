import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'online_api.dart';

/// Push notifications (challenges, "your move", results) on Android.
/// Everything is best effort: a push problem never breaks the app.
///
/// The server sends to FCM registration tokens, so this uses the token API.
// ignore_for_file: deprecated_member_use
class PushService {
  PushService(this._api);

  final OnlineApi _api;
  bool _ready = false;
  String? _token;
  StreamSubscription<String>? _refresh;

  /// Game ids from tapped notifications.
  final _opened = StreamController<String>.broadcast();
  Stream<String> get openedGames => _opened.stream;

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Starts Firebase and listens for taps. Call once at start-up.
  Future<void> init() async {
    if (!supported) return;
    try {
      await Firebase.initializeApp();
      _ready = true;
      FirebaseMessaging.onMessageOpenedApp.listen(_onOpened);
      final first = await FirebaseMessaging.instance.getInitialMessage();
      if (first != null) {
        // Let the first screen build before opening the game.
        Timer(const Duration(milliseconds: 600), () => _onOpened(first));
      }
      if (_api.userId != null) unawaited(register());
    } catch (error) {
      debugPrint('Push start failed: $error');
    }
  }

  void _onOpened(RemoteMessage message) {
    final id = message.data['game_id'];
    if (id is String && id.isNotEmpty) _opened.add(id);
  }

  /// Links this phone to the signed-in player.
  Future<void> register() async {
    if (!_ready || _api.userId == null) return;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await messaging.getToken();
      if (token != null) await _save(token);
      _refresh ??= messaging.onTokenRefresh.listen(_save);
    } catch (error) {
      debugPrint('Push registration failed: $error');
    }
  }

  Future<void> _save(String token) async {
    if (_api.userId == null) return;
    _token = token;
    try {
      await _api.registerDeviceToken(token);
    } catch (error) {
      debugPrint('Saving the push token failed: $error');
    }
  }

  /// Call before signing out so this phone stops getting that player's
  /// notifications.
  Future<void> unregister() async {
    if (!_ready) return;
    try {
      final token = _token ?? await FirebaseMessaging.instance.getToken();
      if (token != null) await _api.unregisterDeviceToken(token);
    } catch (error) {
      debugPrint('Push unregistration failed: $error');
    }
  }
}
