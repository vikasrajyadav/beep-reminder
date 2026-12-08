import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'beep_plan.dart';
import 'beep_settings.dart';

/// Android schedules through flutter_local_notifications. iOS schedules in
/// Swift, so that the watch can change settings while the app is closed.
class BeepScheduler {
  static const _ios = MethodChannel('beep/ios');
  static const _androidApp = MethodChannel('beep/android');
  static const _prefsKey = 'beepSettings';

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void> _queue = Future.value();

  /// How many pending notifications we allow ourselves.
  int get limit => Platform.isIOS ? 64 : 200;

  AndroidFlutterLocalNotificationsPlugin get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()!;

  Future<void> init({required void Function() onWatchChange}) async {
    if (Platform.isIOS) {
      _ios.setMethodCallHandler((call) async {
        if (call.method == 'changed') onWatchChange();
      });
      return;
    }
    tz_data.initializeTimeZones();
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_beep'),
      ),
    );
  }

  Future<BeepSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_prefsKey);
    var settings = json == null
        ? const BeepSettings()
        : BeepSettings.fromMap(jsonDecode(json) as Map<String, dynamic>);
    if (Platform.isIOS) {
      final map = await _ios.invokeMapMethod<String, dynamic>('load');
      if (map != null) {
        final native = BeepSettings.fromMap(map);
        if (native.updatedAt > settings.updatedAt) settings = native;
      }
    }
    return settings;
  }

  Future<bool> requestPermission() async {
    if (Platform.isIOS) {
      return await _ios.invokeMethod<bool>('requestPermission') ?? false;
    }
    if (await _android.requestNotificationsPermission() == false) return false;
    if (await _android.canScheduleExactNotifications() == false) {
      await _android.requestExactAlarmsPermission();
    }
    return await _android.canScheduleExactNotifications() ?? true;
  }

  /// Saves the settings and replaces all scheduled beeps. Calls run in order.
  Future<void> apply(BeepSettings settings) {
    return _queue = _queue.catchError((_) {}).then((_) => _apply(settings));
  }

  Future<void> _apply(BeepSettings s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(s.toMap()));
    if (Platform.isIOS) {
      await _ios.invokeMethod('apply', s.toMap());
      return;
    }

    await _plugin.cancelAllPendingNotifications();
    if (!s.enabled) return;
    final plan = buildPlan(s, DateTime.now(), limit: limit);
    for (final beep in plan.beeps) {
      final isLast = plan.repeat == BeepRepeat.none && beep == plan.beeps.last;
      await _plugin.zonedSchedule(
        id: beep.id,
        title: 'Beep',
        body: isLast
            ? 'Last scheduled beep. Open the app to continue.'
            : 'Every ${s.intervalMinutes} min',
        scheduledDate: tz.TZDateTime.from(beep.at, tz.local),
        notificationDetails: _details(s, s.intervalMinutes),
        // Android delays "while idle" alarms to one per 9 minutes in Doze.
        androidScheduleMode: s.intervalMinutes < 10
            ? AndroidScheduleMode.alarmClock
            : AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: switch (plan.repeat) {
          BeepRepeat.daily => DateTimeComponents.time,
          BeepRepeat.weekly => DateTimeComponents.dayOfWeekAndTime,
          BeepRepeat.none => null,
        },
      );
    }
  }

  /// Plays a sound right now. Returns false if iOS notifications are off.
  Future<bool> test(BeepSettings settings, BeepSound sound) async {
    if (Platform.isIOS) {
      if (!await requestPermission()) return false;
      await _ios.invokeMethod('test', sound.name);
      return true;
    }
    // Not a notification: Android mutes those that come in quick succession.
    await _androidApp.invokeMethod('preview', {
      'sound': sound.file,
      'alarm': settings.silentBeep && sound != BeepSound.vibrate,
    });
    return true;
  }

  NotificationDetails _details(BeepSettings s, int intervalMinutes) {
    // Android fixes a channel's sound and audio usage when it is created, so
    // each combination needs its own channel.
    final quiet = s.sound == BeepSound.vibrate;
    // Alarm audio is the only kind a silent phone still plays.
    final asAlarm = s.silentBeep && !quiet;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        'v2_${s.sound.file}${asAlarm ? '_alarm' : ''}',
        asAlarm ? '${s.sound.label} (also when silent)' : s.sound.label,
        importance: Importance.max,
        priority: Priority.high,
        // Android 15+ turns alarm audio back into notification audio unless
        // the notification is also categorised as an alarm.
        category: asAlarm
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
        audioAttributesUsage: asAlarm
            ? AudioAttributesUsage.alarm
            : AudioAttributesUsage.notification,
        playSound: !quiet,
        sound: quiet ? null : RawResourceAndroidNotificationSound(s.sound.file),
        enableVibration: true,
        vibrationPattern: Int64List.fromList([0, 300]),
        // Old beeps clear themselves instead of piling up.
        timeoutAfter: intervalMinutes * 60000 - 1000,
      ),
    );
  }
}
