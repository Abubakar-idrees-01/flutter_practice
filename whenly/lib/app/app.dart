import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/theme_mode_controller.dart';
import '../core/utils/feedback.dart';
import '../features/notifications/push_listener.dart';
import 'router.dart';

class WhenlyApp extends ConsumerWidget {
  const WhenlyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Whenly',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: scaffoldMessengerKey,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => PushListener(child: child!),
    );
  }
}

/// Shown when the Supabase keys are missing, instead of crashing.
class SetupRequiredApp extends StatelessWidget {
  const SetupRequiredApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Supabase keys are missing.\n\n'
              'Put your Project URL and publishable key in env/dev.json, '
              'then run the app with F5 ("Whenly (dev)").',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
