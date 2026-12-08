import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'beep_settings.dart';

/// Scheduling happens in native code on both platforms: on Android in
/// Beeper.kt (a sound, no notification), on iOS in Swift (a notification,
/// which iOS requires for any sound while the app is closed).
class BeepScheduler {
  static const _ios = MethodChannel('beep/ios');
  static const _android = MethodChannel('beep/android');
  static const _prefsKey = 'beepSettings';

  Future<void> _queue = Future.value();

  /// How many beeps iOS can hold. Android sets one alarm at a time.
  int get limit => Platform.isIOS ? 64 : 1000;

  Future<void> init({required void Function() onWatchChange}) async {
    if (Platform.isIOS) {
      _ios.setMethodCallHandler((call) async {
        if (call.method == 'changed') onWatchChange();
      });
    }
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
    return await _android.invokeMethod<bool>('requestExactAlarms') ?? true;
  }

  /// Android only: whether battery optimization is off for this app.
  Future<bool> batteryExempt() async =>
      !Platform.isAndroid ||
      (await _android.invokeMethod<bool>('batteryExempt') ?? false);

  /// Android only: shows the system dialog to turn battery optimization off.
  Future<void> requestBatteryExemption() async {
    if (Platform.isAndroid) {
      await _android.invokeMethod('requestBatteryExemption');
    }
  }

  /// Saves the settings and replaces the scheduled beeps. Calls run in order.
  Future<void> apply(BeepSettings settings) {
    return _queue = _queue.catchError((_) {}).then((_) => _apply(settings));
  }

  Future<void> _apply(BeepSettings s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(s.toMap()));
    await (Platform.isIOS ? _ios : _android).invokeMethod('apply', s.toMap());
  }

  /// Plays a sound right now. Returns false if iOS notifications are off.
  Future<bool> test(BeepSettings settings, BeepSound sound) async {
    if (Platform.isIOS) {
      if (!await requestPermission()) return false;
      await _ios.invokeMethod('test', sound.name);
      return true;
    }
    await _android.invokeMethod('preview', {
      'sound': sound.name,
      'silentBeep': settings.silentBeep,
    });
    return true;
  }
}
