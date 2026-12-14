import 'package:flutter_test/flutter_test.dart';
import 'package:zztimer/ui/duration_entry.dart';
import 'package:zztimer/ui/format.dart';

DurationEntry typed(String digits) =>
    digits.split('').fold(const DurationEntry.empty(), (e, d) => e.type(d));

void main() {
  test('digits fill in from the right', () {
    expect(typed('510').duration, const Duration(minutes: 5, seconds: 10));
    expect(typed('90').duration, const Duration(seconds: 90));
    expect(typed('10000').duration, const Duration(hours: 1));
  });

  test('leading zeros are ignored and a seventh digit is refused', () {
    expect(typed('00'), const DurationEntry.empty());
    expect(const DurationEntry.empty().type('00').isZero, isTrue);
    final full = typed('123456');
    expect(full.type('7'), full);
    final five = typed('12345');
    expect(five.type('00'), five);
  });

  test('backspace drops the last digit', () {
    expect(typed('510').backspace(), typed('51'));
    expect(const DurationEntry.empty().backspace().isZero, isTrue);
  });

  test('a duration survives the round trip through the keypad', () {
    for (final digits in ['5', '90', '510', '13000', '999999']) {
      final duration = typed(digits).duration;
      expect(DurationEntry.fromDuration(duration).duration, duration);
    }
  });

  test('formatRemaining shows hours only when needed', () {
    expect(formatRemaining(const Duration(milliseconds: 4100)), '0:05');
    expect(formatRemaining(const Duration(minutes: 5, seconds: 10)), '5:10');
    expect(formatRemaining(const Duration(minutes: 90)), '1:30:00');
  });
}
