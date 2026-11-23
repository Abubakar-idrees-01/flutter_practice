import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/router.dart';
import '../../core/supabase/supabase_providers.dart';
import '../../core/utils/feedback.dart';
import '../notices/data/notices_repository.dart';
import '../tasks/data/task_repository.dart';
import 'alarm_service.dart';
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

    _startAlarms();
  }

  Future<void> _startAlarms() async {
    await AlarmService.initialize(onResponse: _onAlarmResponse);
    // The app was closed and the user tapped an alarm (or its buttons).
    final launch = await AlarmService.launchResponse();
    if (launch != null && mounted) await _onAlarmResponse(launch);
  }

  /// The user tapped a ringing alarm, or its Done / Snooze button.
  Future<void> _onAlarmResponse(NotificationResponse response) async {
    final taskId = response.payload;
    if (taskId == null || taskId.isEmpty) return;
    await AlarmService.stop(taskId);
    if (!mounted || ref.read(currentUserProvider) == null) return;

    final repository = ref.read(taskRepositoryProvider);
    final String message;
    try {
      switch (response.actionId) {
        case alarmActionDone:
          await repository.setDone(taskId, done: true);
          message = 'Marked as done';
        case alarmActionSnooze:
          await repository.snooze(
            taskId,
            DateTime.now().add(alarmSnoozeDuration),
          );
          message = 'Snoozed for ${alarmSnoozeDuration.inMinutes} minutes';
        default:
          ref.read(routerProvider).push('/alarm/$taskId');
          return;
      }
    } catch (error) {
      scaffoldMessengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(friendlyError(error))),
      );
      return;
    }
    if (!mounted) return;
    refreshTasks(ref);
    scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(message)),
    );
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
    if (message.data['kind'] == 'notice') {
      ref.invalidate(myNoticesProvider);
      ref.read(routerProvider).push('/notices');
      return;
    }
    final taskId = message.data['task_id'] as String?;
    if (taskId != null && taskId.isNotEmpty) _openTask(taskId);
  }

  void _showInApp(RemoteMessage message) {
    refreshTasks(ref);
    // An alarm that arrives while the app is open: ring, and show its page.
    if (message.data['kind'] == 'alarm') {
      final taskId = message.data['task_id'] as String? ?? '';
      if (taskId.isEmpty) return;
      AlarmService.ringFromPush(message.data);
      ref.read(routerProvider).push('/alarm/$taskId');
      return;
    }
    final title = message.notification?.title;
    if (title == null) return;
    if (message.data['kind'] == 'notice') {
      ref.invalidate(myNoticesProvider);
      scaffoldMessengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(title),
            duration: const Duration(seconds: 6),
            action: SnackBarAction(
              label: 'Read',
              onPressed: () => ref.read(routerProvider).push('/notices'),
            ),
          ),
        );
      return;
    }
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
