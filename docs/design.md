# zztimer design (v1)

Sequential timers for zhan zhuang (standing) practice. Android only, Flutter.
Package `studio.ninthhouse.zztimer`. License AGPL-3.0.

## Problem

Practice is a sequence of poses (currently wuji, then immortal post), 5:00 each
with a 10s transition. The stock Android timer can't chain timers, so the user has
to break the pose to stop the first alarm.

## Core model

- A **timer** has a name, a duration, and an optional sound override.
- Timers form one ordered **sequence**. Order = position in the list.
- Running a sequence: timer ends → chime (2–5s, plays once, optional vibration)
  → the next timer starts **when the chime ends**, so the pose change happens
  after the sound, not over it. Total session time is the sum of the durations
  plus the chimes. (Changed after the engine spike; it was "when the chime
  starts", which made the sum exact.)
- No separate concept for lead-in or transition. They are folded into the
  durations: e.g. 5:10 (10s settle-in + 5:00 wuji) then 5:10 (10s transition +
  5:00 immortal post). Cost: nothing signals the start of a pose. A separate
  short "transition" timer covers that if it's ever wanted, without a model change.

## UI

### List screen (idle)

- Single-column list of timer cards (not the stock 2-column grid, which leaves
  the order ambiguous). Reorder by dragging a handle (`ReorderableListView`).
- Card: sequence number, name (defaults to the duration, e.g. "5m Timer"),
  duration, progress ring, its own play button, delete. Visual style follows the
  stock clock: dark cards, ring, centered time.
- Card play = run **that timer only**.
- Bottom: **Play all** runs the whole sequence in order.
- Add timer (FAB). Tap a card to edit: name, duration (keypad entry like the
  stock app), sound override (or "use default"). When editing, the first digit
  typed replaces the old duration; backspace edits it instead.
- Delete is immediate, with an Undo snack bar instead of a confirmation.
- Settings: global default sound, vibration on/off. Tapping a sound, here or in
  the edit screen, selects and plays it.
- Debug builds only: an "Engine test" button opens a screen with short preset
  sequences and raw session controls, for on-device engine checks.

### Running state

- The current card is highlighted with its ring counting down. The header shows
  position ("2/3") and total time left. The list scrolls to each new current card.
- Controls: **pause/resume, skip to next, stop**, on screen and as notification
  buttons. The button in the current card's ring also pauses and resumes.
- While running: editing, adding, deleting and reordering are locked. Settings is
  hidden too, because a session keeps the settings it started with. Tapping another card's play
  button asks whether to replace the running session.

## Timing engine: the critical part

Must be reliable with the screen off, in Doze, and in silent/Do Not Disturb mode.
A missed or late chime is the main way this app can fail.

- Only the current timer's absolute end time is stored. Every later boundary is
  derived from it (timer i+1 starts exactly when timer i ends), and **one alarm is
  armed at a time**: the next boundary, with `AlarmManager.setAlarmClock` (exact,
  exempt from Doze). It is re-armed after every transition. Arming every boundary
  up front buys nothing: whatever stops the next arm from happening also stops
  the chime, and it adds stale alarms to cancel.
- Seen on device (zztimer/7): with a 5:10 timer running, `dumpsys deviceidle
  force-idle` can't reach deep Doze; with no session it can. The armed alarm
  keeps the phone out of it. Not tested with much longer timers.
- A boundary chains from the *scheduled* end, not from when the alarm arrived,
  so delivery latency (a cold process start, well under 1s) never accumulates.
  The next timer's end is that scheduled end plus the chime's actual length
  (capped at 5s) plus its duration. During the chime the app and the
  notification show the next timer at its full duration, standing still. Session
  time left excludes all chimes, so it also stands still during one. Rejected:
  estimating the chimes still to come, which would make the total differ from
  the sum of the durations the user entered.
  A boundary advances at most one timer; an alarm that isn't due yet (stale or
  duplicate) is a no-op.
- A foreground service with an ongoing notification (current timer, system
  countdown chronometer, pause/resume, skip, stop) keeps the session alive.
- The alarm targets a broadcast receiver, not the service, because AlarmManager
  holds a wake lock only for `onReceive`. The chime holds its own partial wake
  lock while playing.
- The chime plays natively (Kotlin) on the **alarm audio stream**
  (`AudioAttributes.USAGE_ALARM`), so silent/DND don't mute it, and it doesn't
  rely on the Dart engine being alive when the alarm fires. Vibration uses the
  alarm usage too. Capped at 5s.
- Pause = disarm and store the remaining time. Resume = end time from now plus
  remaining. Skip = next timer in full from now, no chime; skipping the last
  timer ends the session; skipping while paused stays paused. The UI shows
  remaining time computed from the absolute end time, never from counting ticks.
- Commands that don't apply to the current state are no-ops, not errors: the app
  and the notification can race.
- Session state is persisted on every change, so an alarm that lands in a fresh
  process resumes it. On load, a running session whose current end is more than
  5s in the past is dropped (reboot clears alarms; such a session is dead).
- **Wall-clock jumps are not handled.** `setAlarmClock` only takes wall-clock
  time, sessions are minutes long, and a manual clock change mid-practice is
  rare. A forward jump fires the alarm early and advances one timer.
- Flutter ↔ native over a platform channel: Dart owns the sequence definition
  and UI; Kotlin owns scheduling, playback and session state. The wire format
  is pinned by `test/fixtures/engine/`, which both test suites read.
- Each timer on the channel carries its stable `id`. Kotlin stores it and sends it
  back in the session state, and that's how the UI finds the running card, also
  after the app was killed and reopened. Rejected: matching on position or
  contents, which can't tell two identical timers apart when one is played alone.
- The session channel sends the current state only to its first listener, so the
  app subscribes once (`SessionNotifier`) and every screen reads from that.
- The countdown repaints only while the app is visible: the foreground service
  keeps Dart timers alive with the screen off, which would waste battery.

### Permissions and service type

Settled in the engine spike (zztimer/1), against the Android docs:

- **`USE_EXACT_ALARM`** (API 33+): granted automatically and can't be revoked;
  meant for alarm-clock and timer apps. **`SCHEDULE_EXACT_ALARM`** with
  `maxSdkVersion="32"` covers Android 12/12L, where it's pre-granted but
  revocable; that is the only case where `start` reports `exactAlarmDenied`.
  If it's revoked mid-session the session stops rather than run silently.
- **Foreground-service type `systemExempted`** (with
  `FOREGROUND_SERVICE_SYSTEM_EXEMPTED`): the docs allow it for "Apps holding
  `SCHEDULE_EXACT_ALARM` or `USE_EXACT_ALARM` permission." Rejected alternative:
  `specialUse`, which needs a free-text justification reviewed in Play Console.
- **`POST_NOTIFICATIONS`** (API 33+): requested before the first start. A
  denial doesn't block a session; the chime still fires, only the notification
  controls are hidden.
- **`VIBRATE`**, and **`WAKE_LOCK`** for the chime's playback wake lock.
- **minSdk 26** (Android 8): notification channels, `VibrationEffect` and
  `Notification.Builder(ctx, channel)` without version branches.

## Sounds

- 4–5 bundled options, 2–5s, played once.
- Only CC0 (e.g. freesound.org with the CC0 filter) or self-synthesised (sox or a
  script: singing bowl, wood block, bell). No Pixabay-style licenses (they don't
  allow redistribution in a public repo).
- `assets/sounds/` is the only copy. Gradle generates `res/raw` from it at build
  time (dashes become underscores), and Kotlin refers to the files as `R.raw.*`
  (`BundledChime`): a missing file fails the build, and release resource
  shrinking sees the references. Rejected: the Flutter asset bundle via
  `AssetManager`, where a wrong path only shows up as silence at runtime.
- A null or unknown sound id plays the default chime, `bells_2s`, never silence.
- The channel's `previewChime` (`{soundId}`) plays one chime without vibration on
  the alarm stream and never touches the session. A new preview replaces the
  last one; a session's chime cuts a preview off.
- Record each sound's source and license in `assets/sounds/LICENSES.md`.

## Storage

Local only: the timer list and settings as JSON via `shared_preferences`. No
database.

- Two keys, `sequence` (`{"timers": [...]}`) and `settings`. The sequence is an
  object so v2 routines can add a name to it.
- A timer's name is stored only if the user set one; otherwise it is derived from
  the duration and follows later edits.
- Chimes are stored and sent to the engine by a fixed id: the file name with
  underscores (`bells_2s`), so it's valid as an Android resource name. An unknown
  id falls back to the default chime.
- First run: an empty list; default chime `bells_2s`, vibration on. A starter
  practice may come with v2 routines.
- Unreadable data loads as defaults instead of blocking the app, and is
  overwritten by the next save.

## Out of scope for v1

- Subset selection (checkboxes). Superseded by routines.
- Routines / saved presets: **v2**.
- Separate chime volume setting.
- Audio focus/ducking for other playing audio.
- Practice log, streaks.
- Mid-timer interval chimes.
