import 'dart:async';
import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import 'about.dart';
import 'beep_plan.dart';
import 'beep_scheduler.dart';
import 'beep_settings.dart';
import 'widgets.dart';

void main() {
  registerAssetLicenses();
  runApp(const BeepApp());
}

class BeepApp extends StatelessWidget {
  const BeepApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const CupertinoApp(
      title: 'Beep Reminder',
      debugShowCheckedModeBanner: false,
      theme: CupertinoThemeData(primaryColor: accentColor),
      home: HomePage(),
    );
  }
}

const _dayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

String _short(int day) => _dayNames[day - 1].substring(0, 3);

String _daySummary(Set<int> days) {
  if (days.length == 7) return 'Every Day';
  if (days.isEmpty) return 'Never';
  if (days.length == 5 && days.every((d) => d <= 5)) return 'Weekdays';
  if (days.length == 2 && days.containsAll({6, 7})) return 'Weekends';
  return (days.toList()..sort()).map(_short).join(' ');
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  static const _presets = {5: '5 min', 15: '15 min', 30: '30 min', 60: '1 hr'};

  /// Segment value for "Custom".
  static const _custom = 0;

  static const _soundIcons = {
    BeepSound.beep: CupertinoIcons.bell,
    BeepSound.doubleBeep: CupertinoIcons.bell_circle,
    BeepSound.chime: CupertinoIcons.music_note_2,
    BeepSound.vibrate: CupertinoIcons.waveform,
  };

  final _scheduler = BeepScheduler();
  BeepSettings? _settings;

  /// Android: battery optimization is off for this app.
  bool _batteryExempt = true;

  /// Fires once, at the next beep, so the shown time moves on. Only runs
  /// while the app is on screen.
  Timer? _tick;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    _tick?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _armTick() {
    _tick?.cancel();
    _tick = null;
    final s = _settings;
    if (!_visible || s == null || !s.enabled) return;
    final now = DateTime.now();
    final beeps = buildPlan(s, now, limit: 1).beeps;
    if (beeps.isEmpty) return;
    _tick = Timer(
      beeps.first.at.difference(now) + const Duration(seconds: 1),
      () {
        if (!mounted) return;
        setState(() {});
        _armTick();
      },
    );
  }

  Future<void> _start() async {
    await _scheduler.init(onWatchChange: _refresh);
    await _refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
    if (_visible && _settings != null) {
      _refresh();
    } else {
      _armTick();
    }
  }

  /// Loads the latest settings and schedules again, which also tops up
  /// non-repeating beeps.
  Future<void> _refresh() async {
    final settings = await _scheduler.load();
    final exempt = await _scheduler.batteryExempt();
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _batteryExempt = exempt;
    });
    _armTick();
    await _run(_scheduler.apply(settings));
  }

  Future<void> _change(BeepSettings next) async {
    HapticFeedback.selectionClick();
    final stamped = next.copyWith(
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    setState(() => _settings = stamped);
    _armTick();
    await _run(_scheduler.apply(stamped));
  }

  Future<void> _run(Future<void> action) async {
    try {
      await action;
    } catch (error) {
      _alert('Could Not Schedule Beeps', '$error');
    }
  }

  void _alert(String title, String message) {
    if (!mounted) return;
    showCupertinoDialog<void>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _permissionAlert() => _alert(
    'Notifications Are Off',
    'Allow notifications and alarms for Beep Reminder in system settings.',
  );

  Future<void> _toggle() async {
    final settings = _settings!;
    if (!settings.enabled && !await _scheduler.requestPermission()) {
      _permissionAlert();
      return;
    }
    HapticFeedback.mediumImpact();
    await _change(_settings!.copyWith(enabled: !settings.enabled));
    // Battery saving is the usual reason beeps stop. The answer shows up
    // when the app resumes after Android's dialog.
    if (!settings.enabled && !_batteryExempt) {
      await _scheduler.requestBatteryExemption();
    }
  }

  Future<void> _preview(BeepSound sound) async {
    await _run(() async {
      if (!await _scheduler.test(_settings!, sound)) _permissionAlert();
    }());
  }

  Future<void> _customInterval() async {
    var picked = Duration(minutes: _settings!.intervalMinutes);
    final done = await showWheelSheet(
      context,
      title: '1 min to 12 hr',
      picker: CupertinoTimerPicker(
        mode: CupertinoTimerPickerMode.hm,
        initialTimerDuration: picked,
        onTimerDurationChanged: (value) => picked = value,
      ),
    );
    if (!done) return;
    await _change(
      _settings!.copyWith(intervalMinutes: picked.inMinutes.clamp(1, 720)),
    );
  }

  Future<void> _pickTime({required bool isStart}) async {
    final current = isStart ? _settings!.startMinute : _settings!.endMinute;
    var picked = current;
    final done = await showWheelSheet(
      context,
      title: isStart ? 'From' : 'To',
      picker: CupertinoDatePicker(
        mode: CupertinoDatePickerMode.time,
        use24hFormat: MediaQuery.alwaysUse24HourFormatOf(context),
        initialDateTime: DateTime(2000, 1, 1, current ~/ 60, current % 60),
        onDateTimeChanged: (value) => picked = value.hour * 60 + value.minute,
      ),
    );
    if (!done) return;
    await _change(
      isStart
          ? _settings!.copyWith(startMinute: picked)
          : _settings!.copyWith(endMinute: picked),
    );
  }

  Future<void> _openRepeat() async {
    await Navigator.push(
      context,
      CupertinoPageRoute<void>(
        title: 'Repeat',
        builder: (_) => RepeatPage(
          days: _settings!.days,
          onChanged: (days) => _change(_settings!.copyWith(days: days)),
        ),
      ),
    );
  }

  String _formatTime(int minute) {
    final hour = minute ~/ 60;
    final minutes = '${minute % 60}'.padLeft(2, '0');
    if (MediaQuery.alwaysUse24HourFormatOf(context)) {
      return '${'$hour'.padLeft(2, '0')}:$minutes';
    }
    final twelve = hour % 12 == 0 ? 12 : hour % 12;
    return '$twelve:$minutes ${hour < 12 ? 'AM' : 'PM'}';
  }

  String _formatClock(DateTime at) => _formatTime(at.hour * 60 + at.minute);

  Widget _status(BeepSettings s) {
    if (!s.enabled) {
      return StatusCard(
        running: false,
        headline: 'Off',
        caption: 'Every ${s.intervalMinutes} min',
        onToggle: _toggle,
      );
    }
    final now = DateTime.now();
    final plan = buildPlan(s, now, limit: _scheduler.limit);
    if (plan.beeps.isEmpty) {
      return StatusCard(
        running: true,
        headline: 'No Days',
        caption: 'Choose a day under Repeat',
        onToggle: _toggle,
      );
    }

    final next = plan.beeps.first.at;
    final last = plan.beeps.last.at;
    final today = next.day == now.day && next.difference(now).inHours < 24;
    return StatusCard(
      running: true,
      headline: _formatClock(next),
      caption: today
          ? 'Next beep, then every ${s.intervalMinutes} min'
          : 'Next beep on ${_dayNames[next.weekday - 1]}',
      notice: Platform.isIOS && plan.repeat == BeepRepeat.none
          ? 'Scheduled until ${_short(last.weekday)} ${_formatClock(last)}. '
                'Open the app before then.'
          : null,
      onToggle: _toggle,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _settings;
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      child: s == null
          ? const Center(child: CupertinoActivityIndicator())
          : CustomScrollView(
              slivers: [
                CupertinoSliverNavigationBar(
                  largeTitle: const Text('Beep Reminder'),
                  trailing: CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => Navigator.push(
                      context,
                      CupertinoPageRoute<void>(
                        title: 'About',
                        builder: (_) => const AboutPage(),
                      ),
                    ),
                    child: const Icon(
                      CupertinoIcons.info_circle,
                      semanticLabel: 'About and licenses',
                    ),
                  ),
                ),
                SliverSafeArea(
                  top: false,
                  minimum: const EdgeInsets.only(bottom: 24),
                  sliver: SliverList.list(
                    children: [
                      _status(s),
                      _intervalSection(s),
                      _scheduleSection(s),
                      _soundSection(s),
                      _silentSection(s),
                      if (Platform.isAndroid) _reliabilitySection(),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _segments<T extends Object>({
    required T value,
    required Map<T, String> options,
    required ValueChanged<T> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: SizedBox(
        width: double.infinity,
        child: CupertinoSlidingSegmentedControl<T>(
          groupValue: value,
          onValueChanged: (next) {
            if (next != null) onChanged(next);
          },
          children: {
            for (final option in options.entries)
              option.key: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(option.value),
                ),
              ),
          },
        ),
      ),
    );
  }

  Widget _intervalSection(BeepSettings s) {
    final isCustom = !_presets.containsKey(s.intervalMinutes);
    return Section(
      header: 'Beep every',
      children: [
        _segments<int>(
          value: isCustom ? _custom : s.intervalMinutes,
          options: {..._presets, _custom: 'Custom'},
          onChanged: (minutes) => minutes == _custom
              ? _customInterval()
              : _change(s.copyWith(intervalMinutes: minutes)),
        ),
        if (isCustom)
          CupertinoListTile(
            title: const Text('Custom interval'),
            additionalInfo: Text('${s.intervalMinutes} min'),
            trailing: const CupertinoListTileChevron(),
            onTap: _customInterval,
          ),
      ],
    );
  }

  Widget _scheduleSection(BeepSettings s) {
    return Section(
      header: 'Schedule',
      footer: s.activeHoursEnabled
          ? null
          : 'Beeps day and night until you press Stop.',
      children: [
        CupertinoListTile(
          title: const Text('Active Hours'),
          trailing: CupertinoSwitch(
            value: s.activeHoursEnabled,
            onChanged: (on) => _change(s.copyWith(activeHoursEnabled: on)),
          ),
        ),
        if (s.activeHoursEnabled) ...[
          CupertinoListTile(
            title: const Text('From'),
            additionalInfo: Text(_formatTime(s.startMinute)),
            trailing: const CupertinoListTileChevron(),
            onTap: () => _pickTime(isStart: true),
          ),
          CupertinoListTile(
            title: const Text('To'),
            additionalInfo: Text(_formatTime(s.endMinute)),
            trailing: const CupertinoListTileChevron(),
            onTap: () => _pickTime(isStart: false),
          ),
          CupertinoListTile(
            title: const Text('Repeat'),
            additionalInfo: Text(_daySummary(s.days)),
            trailing: const CupertinoListTileChevron(),
            onTap: _openRepeat,
          ),
        ],
      ],
    );
  }

  Widget _soundSection(BeepSettings s) {
    return Section(
      header: 'Sound',
      children: [
        for (final sound in BeepSound.values)
          CupertinoListTile(
            leading: Icon(_soundIcons[sound]),
            title: Text(sound.label),
            onTap: () => _change(s.copyWith(sound: sound)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (s.sound == sound)
                  const Icon(
                    CupertinoIcons.check_mark,
                    size: 20,
                    semanticLabel: 'Selected',
                  ),
                CupertinoButton(
                  padding: const EdgeInsets.only(left: 12),
                  minimumSize: const Size.square(44),
                  onPressed: () => _preview(sound),
                  child: Icon(
                    CupertinoIcons.play_circle,
                    semanticLabel: 'Play ${sound.label}',
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _reliabilitySection() {
    return Section(
      header: 'Reliability',
      footer: _batteryExempt
          ? 'Android will not pause beeps to save battery. If your phone has '
                'its own battery saver (Xiaomi, Samsung, Oppo, Vivo, OnePlus), '
                'also allow the app to run in the background there.'
          : 'Battery saving can delay or stop beeps. Tap above and choose '
                'Allow.',
      children: [
        CupertinoListTile(
          title: const Text('Battery optimization'),
          additionalInfo: Text(_batteryExempt ? 'Off' : 'On'),
          trailing: _batteryExempt
              ? const Icon(
                  CupertinoIcons.check_mark_circled_solid,
                  color: CupertinoColors.systemGreen,
                  semanticLabel: 'Beeps are protected',
                )
              : const Icon(
                  CupertinoIcons.exclamationmark_triangle_fill,
                  color: CupertinoColors.systemOrange,
                  semanticLabel: 'Beeps may be delayed',
                ),
          onTap: _batteryExempt ? null : _scheduler.requestBatteryExemption,
        ),
      ],
    );
  }

  Widget _silentSection(BeepSettings s) {
    if (!Platform.isAndroid) {
      return const Section(
        header: 'Silent mode',
        footer:
            'With the silent switch on, iPhone and Apple Watch only vibrate.',
        children: [CupertinoListTile(title: Text('Vibrate'))],
      );
    }
    return Section(
      header: 'When phone is silent',
      footer: s.sound == BeepSound.vibrate
          ? '"Vibrate only" is selected, so no sound plays.'
          : s.silentBeep
          ? 'Plays a short beep at your alarm volume, even in silent mode.'
          : 'No sound. Gives a short buzz when the phone is on Vibrate. A '
                'fully muted phone stays still.',
      children: [
        _segments<bool>(
          value: s.silentBeep,
          options: const {false: 'Vibrate', true: 'Short Beep'},
          onChanged: (beep) => _change(s.copyWith(silentBeep: beep)),
        ),
      ],
    );
  }
}

/// The list of weekdays with check marks, as in the iOS Clock app.
class RepeatPage extends StatefulWidget {
  const RepeatPage({super.key, required this.days, required this.onChanged});

  final Set<int> days;
  final ValueChanged<Set<int>> onChanged;

  @override
  State<RepeatPage> createState() => _RepeatPageState();
}

class _RepeatPageState extends State<RepeatPage> {
  late Set<int> _days = widget.days;

  void _toggle(int day) {
    setState(() {
      _days = _days.contains(day) ? _days.difference({day}) : {..._days, day};
    });
    widget.onChanged(_days);
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemGroupedBackground,
      navigationBar: const CupertinoNavigationBar(middle: Text('Repeat')),
      child: SafeArea(
        child: ListView(
          children: [
            Section(
              header: 'Days',
              children: [
                for (var day = 1; day <= 7; day++)
                  CupertinoListTile(
                    title: Text(_dayNames[day - 1]),
                    trailing: _days.contains(day)
                        ? const Icon(
                            CupertinoIcons.check_mark,
                            size: 20,
                            semanticLabel: 'Selected',
                          )
                        : null,
                    onTap: () => _toggle(day),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
