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

  /// Wall-clock end of the current timer. Every later boundary is derived
  /// from it: timer i+1 starts exactly when timer i ends.
  final DateTime currentEndsAt;

  DateTime get sessionEndsAt => currentEndsAt.add(remainingAfterCurrent);

  /// Clamped at zero: a late boundary event must not show negative time.
  Duration currentRemaining(DateTime now) =>
      _clamp(currentEndsAt.difference(now));

  Duration sessionRemaining(DateTime now) =>
      _clamp(sessionEndsAt.difference(now));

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
