import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/router.dart';
import '../../core/supabase/supabase_providers.dart';
import '../../core/utils/feedback.dart';
import '../tasks/data/task_repository.dart';
import 'push_service.dart';

/// Sits above the whole app: registers the phone for push, shows a banner for
/// notifications that arrive while the app is open, and opens the task when a
/// notification is tapped.
class PushListener extends ConsumerStatefulWidget {
  const PushListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PushListener> createState() => _PushListenerState();
}

class _PushListenerState extends ConsumerState<PushListener> {
  final _subscriptions = <StreamSubscription<RemoteMessage>>[];

  @override
  void initState() {
    super.initState();
    if (!pushSupported) return;

    ref.read(pushServiceProvider).register();
    ref.listenManual(currentUserProvider, (previous, next) {
      if (next != null && next.id != previous?.id) {
        ref.read(pushServiceProvider).register();
      }
    });

    _subscriptions
      ..add(FirebaseMessaging.onMessage.listen(_showInApp))
      ..add(FirebaseMessaging.onMessageOpenedApp.listen(_open));
    // The app was closed and the user tapped a notification to start it.
    FirebaseMessaging.instance.getInitialMessage().then((message) {
      if (message != null && mounted) _open(message);
    });
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }

  void _openTask(String taskId) {
    refreshTasks(ref);
    ref.read(routerProvider).push('/tasks/$taskId');
  }

  void _open(RemoteMessage message) {
    final taskId = message.data['task_id'] as String?;
    if (taskId != null && taskId.isNotEmpty) _openTask(taskId);
  }

  void _showInApp(RemoteMessage message) {
    refreshTasks(ref);
    final title = message.notification?.title;
    if (title == null) return;
    final taskId = message.data['task_id'] as String?;
    scaffoldMessengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(title),
          duration: const Duration(seconds: 6),
          action: (taskId == null || taskId.isEmpty)
              ? null
              : SnackBarAction(
                  label: 'View',
                  onPressed: () => _openTask(taskId),
                ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
