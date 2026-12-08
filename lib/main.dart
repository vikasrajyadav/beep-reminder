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
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Drives the countdown.
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_settings?.enabled ?? false) setState(() {});
    });
    _start();
  }

  @override
  void dispose() {
    _clock?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _start() async {
    await _scheduler.init(onWatchChange: _refresh);
    await _refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _settings != null) _refresh();
  }

  /// Loads the latest settings and schedules again, which also tops up
  /// non-repeating beeps.
  Future<void> _refresh() async {
    final settings = await _scheduler.load();
    if (!mounted) return;
    setState(() => _settings = settings);
    await _run(_scheduler.apply(settings));
  }

  Future<void> _change(BeepSettings next) async {
    HapticFeedback.selectionClick();
    final stamped = next.copyWith(
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    setState(() => _settings = stamped);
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

  Widget _timer(BeepSettings s) {
    if (!s.enabled) {
      return TimerCard(
        running: false,
        progress: 0,
        headline: 'Off',
        caption: 'Every ${s.intervalMinutes} min',
        onToggle: _toggle,
      );
    }
    final now = DateTime.now();
    final plan = buildPlan(s, now, limit: _scheduler.limit);
    if (plan.beeps.isEmpty) {
      return TimerCard(
        running: true,
        progress: 0,
        headline: 'No Days',
        caption: 'Choose a day under Repeat',
        onToggle: _toggle,
      );
    }

    final next = plan.beeps.first.at;
    final left = next.difference(now);
    final interval = Duration(minutes: s.intervalMinutes);
    // Further away than one interval means we are outside active hours.
    final counting = left <= interval;
    final seconds = (left.inMilliseconds / 1000).ceil();
    final hours = seconds ~/ 3600;
    final countdown = [
      if (hours > 0) '$hours',
      '${seconds % 3600 ~/ 60}'.padLeft(2, '0'),
      '${seconds % 60}'.padLeft(2, '0'),
    ].join(':');
    final last = plan.beeps.last.at;

    return TimerCard(
      running: true,
      progress: counting
          ? 1 - left.inMilliseconds / interval.inMilliseconds
          : 0,
      headline: counting ? countdown : _formatClock(next),
      caption: counting
          ? 'Next beep at ${_formatClock(next)}'
          : 'Resumes ${_short(next.weekday)}',
      notice: plan.repeat == BeepRepeat.none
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
                      _timer(s),
                      _intervalSection(s),
                      _scheduleSection(s),
                      _soundSection(s),
                      _silentSection(s),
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
