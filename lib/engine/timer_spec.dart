import 'package:flutter/foundation.dart';

/// One timer in a sequence.
@immutable
final class TimerSpec {
  const TimerSpec({
    required this.id,
    required this.name,
    required this.duration,
    this.soundId,
  });

  /// Decodes a channel payload. Throws [StateError] on a malformed map: the
  /// payload comes from our own Kotlin side, so a bad shape is a contract bug.
  factory TimerSpec.fromWire(Map<Object?, Object?> wire) => switch (wire) {
    {
      'id': final String id,
      'name': final String name,
      'durationMs': final int ms,
    } =>
      TimerSpec(
        id: id,
        name: name,
        duration: Duration(milliseconds: ms),
        soundId: switch (wire['soundId']) {
          null => null,
          final String id => id,
          final other => throw StateError('invariant: soundId is $other'),
        },
      ),
    _ => throw StateError('invariant: malformed timer $wire'),
  };

  /// Opaque to the engine, which reports it back in the session state. Tells
  /// the UI which card is running, also after the app was killed and reopened.
  final String id;

  final String name;
  final Duration duration;

  /// Sound override; null means the session default.
  final String? soundId;

  Map<String, Object?> toWire() => {
    'id': id,
    'name': name,
    'durationMs': duration.inMilliseconds,
    'soundId': soundId,
  };

  @override
  bool operator ==(Object other) =>
      other is TimerSpec &&
      other.id == id &&
      other.name == name &&
      other.duration == duration &&
      other.soundId == soundId;

  @override
  int get hashCode => Object.hash(id, name, duration, soundId);
}

/// A non-empty, ordered list of timers, each with a positive duration.
/// Construction throws [ArgumentError] otherwise; the UI never offers an
/// empty sequence or a zero duration, so reaching it is a programmer error.
@immutable
final class Sequence {
  Sequence(Iterable<TimerSpec> timers) : timers = List.unmodifiable(timers) {
    if (this.timers.isEmpty) {
      throw ArgumentError.value(timers, 'timers', 'must not be empty');
    }
    if (this.timers.any((t) => t.duration <= Duration.zero)) {
      throw ArgumentError.value(timers, 'timers', 'durations must be positive');
    }
  }

  /// See [TimerSpec.fromWire].
  factory Sequence.fromWire(Object? wire) => switch (wire) {
    final List<Object?> list => Sequence(
      list.map(
        (item) => switch (item) {
          final Map<Object?, Object?> map => TimerSpec.fromWire(map),
          _ => throw StateError('invariant: malformed timer $item'),
        },
      ),
    ),
    _ => throw StateError('invariant: malformed sequence $wire'),
  };

  final List<TimerSpec> timers;

  int get length => timers.length;

  List<Object?> toWire() => [for (final t in timers) t.toWire()];

  @override
  bool operator ==(Object other) =>
      other is Sequence && listEquals(other.timers, timers);

  @override
  int get hashCode => Object.hashAll(timers);
}

/// Session-wide settings sent with `start`.
@immutable
final class SessionSettings {
  const SessionSettings({required this.vibrate, this.defaultSoundId});

  final bool vibrate;

  /// Null means the built-in default chime.
  final String? defaultSoundId;

  Map<String, Object?> toWire() => {
    'vibrate': vibrate,
    'defaultSoundId': defaultSoundId,
  };
}
