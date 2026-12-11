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
  → the next timer starts **when the chime starts**. Total session time is the
  exact sum of the durations.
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
  stock app), sound override (or "use default").
- Settings: global default sound, vibration on/off.

### Running state

- The current card is highlighted with its ring counting down. The header shows
  position ("2/3") and total time left.
- Controls: **pause/resume, skip to next, stop**, on screen and as notification
  buttons.
- While running: editing and reordering are locked. Tapping another card's play
  button asks whether to replace the running session.

## Timing engine: the critical part

Must be reliable with the screen off, in Doze, and in silent/Do Not Disturb mode.
A missed or late chime is the main way this app can fail.

- On start, compute the absolute clock time of every boundary and schedule each
  with `AlarmManager.setAlarmClock` (exact, exempt from Doze).
- A foreground service with an ongoing notification (current timer, time left,
  controls) keeps the session alive.
- The chime plays natively (Kotlin) on the **alarm audio stream**
  (`AudioAttributes.USAGE_ALARM`), so silent/DND don't mute it, and it doesn't
  rely on the Dart engine being alive when the alarm fires.
- Pause = cancel the scheduled alarms and store the remaining time. Resume/skip =
  recompute absolute times and reschedule. The UI shows remaining time computed
  from the absolute end times, never from counting ticks.
- Flutter ↔ native over a platform channel: Dart owns the sequence definition
  and UI; Kotlin owns scheduling and playback.

To verify in the engine spike: foreground-service type for Android 14+
(`specialUse` likely), exact-alarm permission (`USE_EXACT_ALARM` vs
`SCHEDULE_EXACT_ALARM`), `POST_NOTIFICATIONS`, `VIBRATE`.

## Sounds

- 4–5 bundled options, 2–5s, played once.
- Only CC0 (e.g. freesound.org with the CC0 filter) or self-synthesised (sox or a
  script: singing bowl, wood block, bell). No Pixabay-style licenses (they don't
  allow redistribution in a public repo).
- Record each sound's source and license in `assets/sounds/LICENSES.md`.

## Storage

Local only: the timer list and settings as JSON via `shared_preferences`. No
database.

## Out of scope for v1

- Subset selection (checkboxes). Superseded by routines.
- Routines / saved presets: **v2**.
- Separate chime volume setting.
- Audio focus/ducking for other playing audio.
- Practice log, streaks.
- Mid-timer interval chimes.
