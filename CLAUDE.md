# zztimer

Android-only Flutter app (`studio.ninthhouse.zztimer`, AGPL-3.0): sequential timers
for zhan zhuang practice. Read `docs/design.md` before starting any task. It is the
source of truth for scope, and anything listed under "Out of scope for v1" stays out
unless Josh says otherwise.

## Tasks

Tracked in yojana, project `zztimer`. "Do zztimer/N" follows the global execution
discipline. When a task settles a design question (permissions, foreground-service
type, channel contract), update `docs/design.md` in the same commit.

## Commands

```bash
flutter analyze        # must be clean; house lint baseline in analysis_options.yaml
flutter test
flutter build apk --debug
flutter run            # Josh's device; he does all on-device and visual verification
```

## Rules

- **Timing reliability comes first.** The chime has to fire on time with the screen
  off, in Doze and in silent/DND. Never drive boundaries from Dart timers or tick
  counting. Kotlin schedules (`AlarmManager.setAlarmClock`) and plays the chime
  (`USAGE_ALARM`); Dart only shows remaining time computed from absolute end times.
- Changes to the engine can't be verified by an emulator run alone. Say which
  on-device checks (screen off, Doze, DND) Josh still needs to run, and don't mark
  engine work done before he has.
- **Sound assets:** CC0 or self-synthesised only, because the repo is public under
  AGPL. Every file in `assets/sounds/` needs an entry in `assets/sounds/LICENSES.md`;
  commit the synthesis scripts.
- `analysis_options.yaml` is the house baseline (from `vidhi/vidhi-dart/`). Don't
  weaken it. `test/analysis_options.yaml` turns off only `cascade_invocations`.
- No screenshots; Josh verifies visuals.
