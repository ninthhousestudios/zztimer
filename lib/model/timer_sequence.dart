import 'dart:math';

import 'package:flutter/foundation.dart';

import '../engine/timer_spec.dart';
import 'practice_timer.dart';

/// The user's ordered timers. Order is position in the list. Unlike the
/// engine's [Sequence] it may be empty: the user can delete every timer.
@immutable
final class TimerSequence {
  /// Throws [ArgumentError] if two timers share an id.
  TimerSequence(Iterable<PracticeTimer> timers)
    : timers = List.unmodifiable(timers) {
    if (!_idsAreUnique(this.timers)) {
      throw ArgumentError.value(timers, 'timers', 'ids must be unique');
    }
  }

  /// Throws [FormatException] on malformed data.
  factory TimerSequence.fromJson(Object? json) {
    if (json case {'timers': final List<Object?> list}) {
      final timers = list.map(PracticeTimer.fromJson).toList();
      if (_idsAreUnique(timers)) return TimerSequence(timers);
    }
    throw FormatException('malformed sequence', json);
  }

  final List<PracticeTimer> timers;

  TimerSequence add(PracticeTimer timer) => TimerSequence([...timers, timer]);

  /// Puts [timer] at [index], or at the end if the list is shorter than that.
  TimerSequence insert(int index, PracticeTimer timer) =>
      TimerSequence([...timers]..insert(min(index, timers.length), timer));

  /// Replaces the timer that has the same id as [timer].
  TimerSequence update(PracticeTimer timer) => TimerSequence([
    for (final t in timers)
      if (t.id == timer.id) timer else t,
  ]);

  TimerSequence remove(String id) =>
      TimerSequence(timers.where((t) => t.id != id));

  /// Moves the timer at [from] so that it ends up at index [to]. These are the
  /// indices `ReorderableListView.onReorderItem` reports (not the deprecated
  /// `onReorder`, whose new index is off by one when moving down).
  TimerSequence move(int from, int to) {
    final moved = [...timers];
    final timer = moved.removeAt(from);
    moved.insert(to, timer);
    return TimerSequence(moved);
  }

  /// What "Play all" runs; null when there is nothing to play.
  Sequence? toEngine() =>
      timers.isEmpty ? null : Sequence(timers.map((t) => t.toSpec()));

  /// An object rather than a bare list, so v2 routines can add a name.
  Map<String, Object?> toJson() => {
    'timers': [for (final t in timers) t.toJson()],
  };

  static bool _idsAreUnique(List<PracticeTimer> timers) =>
      {for (final t in timers) t.id}.length == timers.length;

  @override
  bool operator ==(Object other) =>
      other is TimerSequence && listEquals(other.timers, timers);

  @override
  int get hashCode => Object.hashAll(timers);
}
