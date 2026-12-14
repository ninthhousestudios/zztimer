# zztimer

<img src="android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" width="96" alt="zztimer icon: a painted wheel of the seasons">

Sequential timers for zhan zhuang (standing) practice, on Android.

A practice is a series of poses, each held for a few minutes. The stock Android timer
can't chain timers, so you have to break the pose to stop the first alarm. zztimer
runs a list of timers back to back: when one ends, a short chime plays once and the
next one starts. Nothing to dismiss.

## Features

- An ordered list of timers. Drag to reorder, tap to edit.
- Play the whole list, or just one timer.
- Pause, skip and stop, in the app and from the notification.
- Five bundled chimes, with a default and an optional choice per timer. Vibration is
  optional.
- Chimes play on the alarm stream, so silent mode doesn't mute them. Boundaries are
  scheduled as exact alarms, so they don't depend on the screen being on.
- Everything is stored on the device.

Each timer starts after the previous chime finishes. To leave time for changing pose,
add it to the duration: 5:10 gives 10 seconds to settle and 5 minutes of standing.

## Limitations

- A running session doesn't survive a reboot.
- Changing the system clock during a session shifts the current timer.
- There is one list; saved routines are planned for v2.

## Building

Requires Flutter (Dart 3.13.3 or later) and the Android SDK. The app runs on
Android 8.0 (API 26) and up.

```bash
flutter run                 # debug build on a connected device
flutter build apk --debug   # build/app/outputs/flutter-apk/app-debug.apk
```

Release builds are currently signed with the debug key.

## Development

```bash
flutter analyze
flutter test
cd android && ./gradlew :app:testDebugUnitTest   # Kotlin engine tests
```

`gradlew` isn't committed; the first Flutter Android build creates it.

Dart owns the timer list and the UI. Kotlin owns scheduling, playback and session
state, so a chime doesn't depend on the Flutter engine being alive.
[docs/design.md](docs/design.md) has the full design and the reasons behind it.

| Path | Contents |
|---|---|
| `lib/` | UI, data model, storage, and the Dart side of the platform channel |
| `android/app/src/main/kotlin/` | Timing engine |
| `test/fixtures/engine/` | Channel wire format, read by both test suites |
| `assets/sounds/` | Chimes |
| `tool/` | Scripts that generate the chimes and the launcher icon |

## License

[AGPL-3.0](LICENSE). The chimes are derived from CC0 recordings; sources are listed in
[assets/sounds/LICENSES.md](assets/sounds/LICENSES.md).
