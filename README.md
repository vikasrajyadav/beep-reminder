# Beep Reminder

An open source interval beeper for Android and iPhone, with an Apple Watch
remote. Built with Flutter.

- Beep every 5, 15, 30 minutes, every hour, or any custom 1-720 minutes.
- Optionally only during active hours, on the days you choose.
- Sounds: Beep, Double beep, Chime or Vibrate only.
- Collects no data. The Android release build asks for no internet access.

Beeps are aligned to the clock: from the start of active hours (or midnight),
so "every 15 min" from 9:00 beeps at 9:00, 9:15, 9:30 ...

## Download (Android)

Get the APK from the
[latest release](https://github.com/vikasrajyadav/beep-reminder/releases/latest),
open it on your phone and allow installing from that source. It works on
Android 7.0 or newer.

From 1.0.1 the APK is signed with the project's release key. If you installed
1.0.0, uninstall it: later versions have a new app ID and install as a separate
app, so keeping both would give you double beeps.

## Status

- **Android:** tested on an emulator, not yet on a physical phone.
- **iPhone and Apple Watch:** the code is written but has not been compiled or
  tested yet. Expect to fix some errors. Reports and pull requests are welcome.

## Silent mode (Android)

Choose under "When phone is silent":

- **Vibrate**: no sound. A short buzz when the phone is on Vibrate. A fully
  muted phone neither sounds nor vibrates.
- **Short Beep**: plays through the alarm channel at alarm volume, even when
  the phone is muted (and with the ringer on, too).

Do Not Disturb settings still apply. iPhone and Apple Watch only vibrate in
silent mode.

## Android (from Windows)

1. On the phone: enable Developer options, then USB debugging. Connect by USB.
2. Run:

```powershell
flutter run --release
```

If Gradle fails with `Unable to establish loopback connection`, set this in the
same PowerShell window and run again:

```powershell
$env:JAVA_TOOL_OPTIONS = "-Djdk.net.unixdomain.tmpdir=C:/Users/Public"
```

On some phones (Xiaomi, Oppo, Vivo, Samsung) also set the app's battery use to
"Unrestricted", or the system may delay beeps.

## Release signing (maintainers)

Android only installs an update over an app signed with the same key. Create
that key once, on the machine that builds releases:

```powershell
.\tool\create_signing_key.ps1
```

It asks you for a password, stores the key in `~\.android-keys`, and writes
`android\key.properties` (ignored by git). Back up both the key file and the
password. Release builds then use it automatically:

```powershell
flutter build apk --release
```

Without `key.properties`, for example in a fresh clone, release builds are
signed with the debug key.

## iPhone (on a Mac)

Needs Xcode and Flutter on the Mac. Clone this repository, then:

```sh
flutter pub get
open ios/Runner.xcworkspace   # or ios/Runner.xcodeproj
```

In Xcode: Runner target > Signing & Capabilities > choose your Team. If the
bundle identifier is taken, change it. Then:

```sh
flutter run --release
```

## Apple Watch (on the Mac, once)

1. In Xcode: File > New > Target > watchOS > App. Name it `BeepWatch`, choose
   **Watch App for Existing iOS App** (Runner), interface SwiftUI. Do not
   activate a new scheme if asked.
2. Delete the generated `BeepWatchApp.swift` and `ContentView.swift`.
3. Drag `watch_app/BeepWatchApp.swift` into the project; tick only the watch
   target.
4. Select `ios/Runner/BeepSettings.swift` and, in the File inspector under
   Target Membership, also tick the watch target.
5. Watch target > General: set Minimum Deployments to watchOS 10, and Version
   and Build to match Runner (1.0.1 and 2). Choose your Team under Signing.
6. Runner target > Build Phases: drag **Embed Watch Content** above
   **Thin Binary** (otherwise Xcode reports a dependency cycle).
7. In the watch target's `Assets.xcassets` > AppIcon, drag in
   `watch_app/AppIcon-1024.png`.
8. Select the Runner scheme and your iPhone, then Run. Install the watch app
   from the Watch app on the iPhone if it doesn't appear by itself.

## How the watch behaves

- The iPhone schedules the beeps. The watch app starts, stops and changes them.
- iOS sends each notification to **one** device: the watch (tap on the wrist)
  when the iPhone is locked and the watch is worn and unlocked, otherwise the
  iPhone.
- The watch plays its own system sound; the sound choice applies to the iPhone.
  For vibration only on the wrist, put the watch in Silent Mode.
- If the iPhone is out of reach, a change made on the watch applies when the
  iPhone app is next opened.

## Limits

Phones only hold a set number of pending notifications (iPhone 64, this app
uses up to 200 on Android). When the schedule fits, it repeats forever. When it
doesn't (for example 15 min, 9-6, weekdays only on iPhone), the app shows
"Scheduled until ..." and must be opened before then. Every day 9-6 at 15 min
(the default) fits on both.

## App icon

Original artwork for this project. To change it, edit `tool/make_icons.py` and
run it (needs Python with Pillow):

```sh
python tool/make_icons.py
```

## License

[MIT](LICENSE). Credits and third-party licenses are in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). The beep sound is from
[Itsycal](https://github.com/sfsam/Itsycal) by Sanjay Madan.
