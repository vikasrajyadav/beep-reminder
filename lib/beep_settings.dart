enum BeepSound {
  beep('Beep', 'beep_single'),
  doubleBeep('Double beep', 'beep_double'),
  chime('Chime', 'chime'),
  vibrate('Vibrate only', 'silent');

  const BeepSound(this.label, this.file);

  final String label;

  /// Sound file name, without the .wav extension.
  final String file;
}

const allDays = {1, 2, 3, 4, 5, 6, 7};

/// The same keys are used by the Swift code (ios/Runner/BeepSettings.swift).
class BeepSettings {
  const BeepSettings({
    this.enabled = false,
    this.intervalMinutes = 15,
    this.activeHoursEnabled = true,
    this.startMinute = 9 * 60,
    this.endMinute = 18 * 60,
    this.days = allDays,
    this.sound = BeepSound.beep,
    this.silentBeep = true,
    this.updatedAt = 0,
  });

  final bool enabled;
  final int intervalMinutes;
  final bool activeHoursEnabled;

  /// Minutes after midnight.
  final int startMinute;
  final int endMinute;

  /// 1 = Monday ... 7 = Sunday. Only applies with active hours on.
  final Set<int> days;
  final BeepSound sound;

  /// Android only: also play the sound when the phone is silent.
  final bool silentBeep;

  /// Milliseconds since epoch; the newer of phone and watch settings wins.
  final int updatedAt;

  BeepSettings copyWith({
    bool? enabled,
    int? intervalMinutes,
    bool? activeHoursEnabled,
    int? startMinute,
    int? endMinute,
    Set<int>? days,
    BeepSound? sound,
    bool? silentBeep,
    int? updatedAt,
  }) {
    return BeepSettings(
      enabled: enabled ?? this.enabled,
      intervalMinutes: intervalMinutes ?? this.intervalMinutes,
      activeHoursEnabled: activeHoursEnabled ?? this.activeHoursEnabled,
      startMinute: startMinute ?? this.startMinute,
      endMinute: endMinute ?? this.endMinute,
      days: days ?? this.days,
      sound: sound ?? this.sound,
      silentBeep: silentBeep ?? this.silentBeep,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object> toMap() => {
    'enabled': enabled,
    'intervalMinutes': intervalMinutes,
    'activeHoursEnabled': activeHoursEnabled,
    'startMinute': startMinute,
    'endMinute': endMinute,
    'days': days.toList()..sort(),
    'sound': sound.name,
    // Renamed from 'silentBeep' in 1.0.3, so that phones updating from older
    // versions, which defaulted to vibrate, now beep when silent.
    'beepWhenSilent': silentBeep,
    'updatedAt': updatedAt,
  };

  factory BeepSettings.fromMap(Map<dynamic, dynamic> map) {
    return BeepSettings(
      enabled: map['enabled'] as bool,
      intervalMinutes: map['intervalMinutes'] as int,
      activeHoursEnabled: map['activeHoursEnabled'] as bool,
      startMinute: map['startMinute'] as int,
      endMinute: map['endMinute'] as int,
      days: (map['days'] as List).cast<int>().toSet(),
      sound: BeepSound.values.byName(map['sound'] as String),
      silentBeep: map['beepWhenSilent'] as bool? ?? true,
      updatedAt: map['updatedAt'] as int,
    );
  }
}
