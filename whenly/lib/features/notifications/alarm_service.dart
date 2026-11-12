import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/theme_mode_controller.dart';

const _alarmsEnabledKey = 'alarms_enabled';

/// Ids of the buttons on a ringing alarm.
const alarmActionDone = 'done';
const alarmActionSnooze = 'snooze';

/// How long the Snooze button on the alarm itself snoozes for.
const alarmSnoozeDuration = Duration(minutes: 10);

/// Whether this phone rings alarms. When off, alarm tasks show as a normal
/// notification here. Stored on the device, so it is a per-phone choice.
final alarmsEnabledProvider = NotifierProvider<AlarmsEnabledController, bool>(
  AlarmsEnabledController.new,
);

class AlarmsEnabledController extends Notifier<bool> {
  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(_alarmsEnabledKey) ?? true;

  void set(bool enabled) {
    state = enabled;
    ref.read(sharedPreferencesProvider).setBool(_alarmsEnabledKey, enabled);
  }
}

/// Runs when a push arrives while the app is in the background or closed.
/// Normal notifications are drawn by Android itself; only alarms need us.
@pragma('vm:entry-point')
Future<void> onBackgroundPush(RemoteMessage message) async {
  if (message.data['kind'] != 'alarm') return;
  await AlarmService.ringFromPush(message.data);
}

/// Rings task alarms through a local notification that uses the alarm sound,
/// keeps repeating it, and carries Done / Snooze buttons.
///
/// The buttons open the app instead of working in the background, so there is
/// only ever one place holding the login session.
abstract final class AlarmService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const _alarmChannel = AndroidNotificationChannel(
    'alarms',
    'Task alarms',
    description: 'Rings until you mark the task done or snooze it',
    importance: Importance.max,
    sound: UriAndroidNotificationSound('content://settings/system/alarm_alert'),
    audioAttributesUsage: AudioAttributesUsage.alarm,
  );

  /// Android's FLAG_INSISTENT: repeat the sound until the user responds.
  static const _insistent = 4;

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// [onResponse] is called when the user taps an alarm or one of its buttons
  /// while the app is running.
  static Future<void> initialize({
    DidReceiveNotificationResponseCallback? onResponse,
  }) async {
    if (!supported) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_whenly'),
      ),
      onDidReceiveNotificationResponse: onResponse,
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_alarmChannel);
    _ready = true;
  }

  /// The tap that started the app, if it was started from an alarm.
  static Future<NotificationResponse?> launchResponse() async {
    if (!supported) return null;
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return details.notificationResponse;
  }

  /// Shows the alarm for a push whose data has `task_id`, `title`, `body`.
  static Future<void> ringFromPush(Map<String, dynamic> data) async {
    if (!supported) return;
    final taskId = data['task_id'] as String? ?? '';
    if (taskId.isEmpty) return;
    try {
      // This may run in a background isolate with its own, possibly stale,
      // copy of the preferences.
      final preferences = await SharedPreferences.getInstance();
      await preferences.reload();
      final ring = preferences.getBool(_alarmsEnabledKey) ?? true;

      if (!_ready) await initialize();
      await _plugin.show(
        id: notificationId(taskId),
        title: data['title'] as String? ?? 'Task reminder',
        body: data['body'] as String?,
        payload: taskId,
        notificationDetails: NotificationDetails(
          android: ring ? _alarmDetails : _quietDetails,
        ),
      );
    } catch (error) {
      debugPrint('Showing the alarm failed: $error');
    }
  }

  /// Stops the ringing for [taskId].
  static Future<void> stop(String taskId) async {
    if (!supported) return;
    try {
      await _plugin.cancel(id: notificationId(taskId));
    } catch (error) {
      debugPrint('Stopping the alarm failed: $error');
    }
  }

  /// A stable id per task, so a second alarm for the same task replaces the
  /// first, and [stop] can find it. (String.hashCode is not guaranteed to be
  /// the same in the background isolate.)
  @visibleForTesting
  static int notificationId(String taskId) {
    var hash = 0x811c9dc5;
    for (final unit in taskId.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  static final _alarmDetails = AndroidNotificationDetails(
    _alarmChannel.id,
    _alarmChannel.name,
    channelDescription: _alarmChannel.description,
    importance: Importance.max,
    priority: Priority.max,
    category: AndroidNotificationCategory.alarm,
    visibility: NotificationVisibility.public,
    sound: _alarmChannel.sound,
    audioAttributesUsage: AudioAttributesUsage.alarm,
    fullScreenIntent: true,
    additionalFlags: Int32List.fromList(const [_insistent]),
    // Give up after five minutes instead of ringing forever.
    timeoutAfter: 5 * 60 * 1000,
    actions: const [
      AndroidNotificationAction(
        alarmActionDone,
        'Done',
        showsUserInterface: true,
      ),
      AndroidNotificationAction(
        alarmActionSnooze,
        'Snooze 10 min',
        showsUserInterface: true,
      ),
    ],
  );

  /// Used when the owner of this phone turned alarms off. The `reminders`
  /// channel is created natively in MainActivity.
  static const _quietDetails = AndroidNotificationDetails(
    'reminders',
    'Task reminders',
    importance: Importance.high,
    priority: Priority.high,
  );
}
