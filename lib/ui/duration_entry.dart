import 'package:flutter/foundation.dart';

/// Digits typed on the keypad, read from the right as hhmmss like the stock
/// clock: 5, 1, 0 is 5m 10s. Minutes and seconds may go up to 99 (90 seconds
/// is a valid 1m 30s).
@immutable
final class DurationEntry {
  const DurationEntry.empty() : _value = 0;

  const DurationEntry._(this._value);

  /// Whole seconds only. Anything above 99h 99m 99s, the most the keypad can
  /// enter, is cut to that.
  factory DurationEntry.fromDuration(Duration duration) {
    final total = duration.inSeconds;
    final hours = (total ~/ 3600).clamp(0, 99);
    final afterHours = total - hours * 3600;
    final minutes = (afterHours ~/ 60).clamp(0, 99);
    final seconds = (afterHours - minutes * 60).clamp(0, 99);
    return DurationEntry._(hours * 10000 + minutes * 100 + seconds);
  }

  static const _limit = 1000000;

  /// The typed digits as one number: 5m 10s is 510.
  final int _value;

  int get hours => _value ~/ 10000;
  int get minutes => _value ~/ 100 % 100;
  int get seconds => _value % 100;

  bool get isZero => _value == 0;

  Duration get duration =>
      Duration(hours: hours, minutes: minutes, seconds: seconds);

  /// Appends [digits] ("7" or "00"). Unchanged if they don't fit.
  DurationEntry type(String digits) {
    final next = int.parse('$_value$digits');
    return next < _limit ? DurationEntry._(next) : this;
  }

  DurationEntry backspace() => DurationEntry._(_value ~/ 10);

  @override
  bool operator ==(Object other) =>
      other is DurationEntry && other._value == _value;

  @override
  int get hashCode => _value.hashCode;
}
