import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'core/config/env.dart';
import 'core/theme/theme_mode_controller.dart';
import 'features/notifications/alarm_service.dart';
import 'features/notifications/push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!Env.isConfigured) {
    runApp(const SetupRequiredApp());
    return;
  }

  // Firebase is only used to deliver push notifications.
  if (pushSupported) {
    await Firebase.initializeApp();
    // Lets alarms ring when the app is in the background or closed.
    FirebaseMessaging.onBackgroundMessage(onBackgroundPush);
  }

  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabasePublishableKey,
  );

  final preferences = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      child: const WhenlyApp(),
    ),
  );
}
