import 'dart:math';

import 'package:flutter/foundation.dart';

import '../engine/timer_spec.dart';
import 'chime.dart';

/// A timer as the user defines it. [TimerSpec] is what the engine runs.
@immutable
final class PracticeTimer {
  /// Throws [ArgumentError] unless [duration] is positive.
  PracticeTimer({
    required this.id,
    required this.duration,
    this.customName,
    this.chimeOverride,
  }) {
    if (duration <= Duration.zero) {
      throw ArgumentError.value(duration, 'duration', 'must be positive');
    }
  }

  /// A new timer with a fresh [id].
  PracticeTimer.create({
    required Duration duration,
    String? customName,
    Chime? chimeOverride,
  }) : this(
         id: _newId(),
         duration: duration,
         customName: customName,
         chimeOverride: chimeOverride,
       );

  /// Throws [FormatException] on malformed data. An unknown chime id is not
  /// malformed: the timer falls back to the default chime.
  factory PracticeTimer.fromJson(Object? json) => switch (json) {
    {'id': final String id, 'durationMs': final int ms} when ms > 0 =>
      PracticeTimer(
        id: id,
        duration: Duration(milliseconds: ms),
        customName: switch (json['name']) {
          null => null,
          final String name => name,
          final other => throw FormatException('bad timer name', other),
        },
        chimeOverride: switch (json['chimeId']) {
          null => null,
          final String chimeId => Chime.byId(chimeId),
          final other => throw FormatException('bad timer chimeId', other),
        },
      ),
    _ => throw FormatException('malformed timer', json),
  };

  /// Stable across edits and reordering.
  final String id;

  final Duration duration;

  /// Null when the user hasn't set one; see [name].
  final String? customName;

  /// Null means the global default, see `Settings.chimeFor`.
  final Chime? chimeOverride;

  /// The custom name, else one derived from the duration ("5m 10s Timer"),
  /// which therefore follows later duration changes.
  String get name => customName ?? defaultTimerName(duration);

  TimerSpec toSpec() => TimerSpec(
    id: id,
    name: name,
    duration: duration,
    soundId: chimeOverride?.id,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': customName,
    'durationMs': duration.inMilliseconds,
    'chimeId': chimeOverride?.id,
  };

  static final _random = Random();

  static String _newId() {
    final time = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '$time-${_random.nextInt(1 << 32).toRadixString(36)}';
  }

  @override
  bool operator ==(Object other) =>
      other is PracticeTimer &&
      other.id == id &&
      other.duration == duration &&
      other.customName == customName &&
      other.chimeOverride == chimeOverride;

  @override
  int get hashCode => Object.hash(id, duration, customName, chimeOverride);
}

/// "5m Timer", "5m 10s Timer", "1h 30m Timer".
String defaultTimerName(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;
  final seconds = duration.inSeconds % 60;
  return [
    if (hours > 0) '${hours}h',
    if (minutes > 0) '${minutes}m',
    if (seconds > 0) '${seconds}s',
    'Timer',
  ].join(' ');
}
