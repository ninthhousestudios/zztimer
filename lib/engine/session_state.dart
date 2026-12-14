import 'package:flutter/foundation.dart';

import 'timer_spec.dart';

/// Session state as reported by the native engine. Kotlin is the source of
/// truth; Dart only decodes and renders it.
///
/// Remaining time is always derived from an absolute end time and a caller-
/// supplied `now`, never from counting ticks.
@immutable
sealed class SessionState {
  const SessionState();

  /// Throws [StateError] on a malformed payload (contract bug, see
  /// [TimerSpec.fromWire]).
  factory SessionState.fromWire(Map<Object?, Object?> wire) {
    final kind = wire['kind'];
    if (kind == 'idle') return const Idle();
    final sequence = Sequence.fromWire(wire['sequence']);
    final index = switch (wire['index']) {
      final int i when i >= 0 && i < sequence.length => i,
      final other => throw StateError('invariant: bad index $other'),
    };
    return switch ((kind, wire)) {
      ('running', {'currentEndsAtMs': final int ms}) => Running(
        sequence: sequence,
        index: index,
        currentEndsAt: DateTime.fromMillisecondsSinceEpoch(ms),
      ),
      ('paused', {'currentRemainingMs': final int ms}) => Paused(
        sequence: sequence,
        index: index,
        currentRemaining: Duration(milliseconds: ms),
      ),
      _ => throw StateError('invariant: malformed state $wire'),
    };
  }
}

final class Idle extends SessionState {
  const Idle();

  @override
  bool operator ==(Object other) => other is Idle;

  @override
  int get hashCode => (Idle).hashCode;
}

/// A session in progress, running or paused.
sealed class ActiveSession extends SessionState {
  const ActiveSession({required this.sequence, required this.index});

  final Sequence sequence;

  /// Position of the current timer in [sequence], 0-based.
  final int index;

  TimerSpec get current => sequence.timers[index];

  /// Sum of the durations after the current timer.
  Duration get remainingAfterCurrent => sequence.timers
      .skip(index + 1)
      .fold(Duration.zero, (sum, t) => sum + t.duration);
}

final class Running extends ActiveSession {
  const Running({
    required super.sequence,
    required super.index,
    required this.currentEndsAt,
  });

  /// Wall-clock end of the current timer. Timer i+1 starts when the chime at
  /// the end of timer i finishes, so later boundaries depend on chime length.
  final DateTime currentEndsAt;

  /// Excludes chimes still to come (their length isn't known yet).
  DateTime get sessionEndsAt => currentEndsAt.add(remainingAfterCurrent);

  /// Clamped to [0, current.duration]: a late boundary event must not show
  /// negative time, and during the chime (the timer starts when it ends) the
  /// timer shows its full duration.
  Duration currentRemaining(DateTime now) {
    final d = _clamp(currentEndsAt.difference(now));
    return d > current.duration ? current.duration : d;
  }

  /// Excludes the chime being played, like [currentRemaining], as well as
  /// those still to come.
  Duration sessionRemaining(DateTime now) {
    final d = _clamp(sessionEndsAt.difference(now));
    final full = current.duration + remainingAfterCurrent;
    return d > full ? full : d;
  }

  static Duration _clamp(Duration d) => d.isNegative ? Duration.zero : d;

  @override
  bool operator ==(Object other) =>
      other is Running &&
      other.sequence == sequence &&
      other.index == index &&
      other.currentEndsAt == currentEndsAt;

  @override
  int get hashCode => Object.hash(sequence, index, currentEndsAt);
}

final class Paused extends ActiveSession {
  const Paused({
    required super.sequence,
    required super.index,
    required this.currentRemaining,
  });

  final Duration currentRemaining;

  Duration get sessionRemaining => currentRemaining + remainingAfterCurrent;

  @override
  bool operator ==(Object other) =>
      other is Paused &&
      other.sequence == sequence &&
      other.index == index &&
      other.currentRemaining == currentRemaining;

  @override
  int get hashCode => Object.hash(sequence, index, currentRemaining);
}
