import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_providers.dart';

/// Push is configured for Android so far. iOS needs the Apple app registered
/// in Firebase first; web needs a service worker.
bool get pushSupported =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

final pushServiceProvider = Provider<PushService>(
  (ref) => PushService(ref.watch(supabaseProvider)),
);

/// Links this phone to the signed-in user so the server can notify it.
/// Everything here is best effort: a push problem must never break the app.
///
/// The server sends to FCM registration tokens, so this uses the token API.
/// The newer installation-id API (`register` / `onRegistered`) needs the
/// server to change at the same time.
// ignore_for_file: deprecated_member_use
class PushService {
  PushService(this._client);

  final SupabaseClient _client;
  String? _token;
  StreamSubscription<String>? _refreshSubscription;

  Future<void> register() async {
    if (!pushSupported || _client.auth.currentUser == null) return;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      final token = await messaging.getToken();
      if (token != null) await _save(token);
      _refreshSubscription ??= messaging.onTokenRefresh.listen(_save);
    } catch (error) {
      debugPrint('Push registration failed: $error');
    }
  }

  Future<void> _save(String token) async {
    if (_client.auth.currentUser == null) return;
    _token = token;
    try {
      await _client.rpc(
        'register_device_token',
        params: {'p_token': token, 'p_platform': 'android'},
      );
    } catch (error) {
      debugPrint('Saving the push token failed: $error');
    }
  }

  /// Call before signing out, so this phone stops getting that user's
  /// notifications.
  Future<void> unregister() async {
    if (!pushSupported) return;
    try {
      final token = _token ?? await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await _client.rpc(
          'unregister_device_token',
          params: {'p_token': token},
        );
      }
    } catch (error) {
      debugPrint('Push unregistration failed: $error');
    }
  }
}
