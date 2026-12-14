import 'package:flutter_test/flutter_test.dart';
import 'package:zztimer/engine/session_state.dart';
import 'package:zztimer/engine/timer_spec.dart';

final sequence = Sequence(const [
  TimerSpec(id: 'a', name: 'a', duration: Duration(seconds: 30)),
  TimerSpec(id: 'b', name: 'b', duration: Duration(seconds: 20)),
  TimerSpec(id: 'c', name: 'c', duration: Duration(seconds: 10)),
]);

void main() {
  test('sequence rejects empty and non-positive durations', () {
    expect(() => Sequence(const []), throwsArgumentError);
    expect(
      () => Sequence(const [
        TimerSpec(id: 'x', name: 'x', duration: Duration.zero),
      ]),
      throwsArgumentError,
    );
  });

  group('running', () {
    final endsAt = DateTime.utc(2026, 12, 11, 12);
    final running = Running(
      sequence: sequence,
      index: 1,
      currentEndsAt: endsAt,
    );

    test('remaining comes from the absolute end time', () {
      final now = endsAt.subtract(const Duration(seconds: 7));
      expect(running.currentRemaining(now), const Duration(seconds: 7));
      expect(running.sessionRemaining(now), const Duration(seconds: 17));
      expect(running.sessionEndsAt, endsAt.add(const Duration(seconds: 10)));
    });

    test('during the chime the time left stands at the full duration', () {
      final duringChime = endsAt.subtract(const Duration(seconds: 22));
      expect(
        running.currentRemaining(duringChime),
        const Duration(seconds: 20),
      );
      expect(
        running.sessionRemaining(duringChime),
        const Duration(seconds: 30),
      );
    });

    test('remaining clamps at zero after the end', () {
      final late = endsAt.add(const Duration(seconds: 1));
      expect(running.currentRemaining(late), Duration.zero);
      expect(running.sessionRemaining(late), const Duration(seconds: 9));
    });
  });

  test('paused session remaining adds the later timers', () {
    final paused = Paused(
      sequence: sequence,
      index: 0,
      currentRemaining: const Duration(seconds: 12),
    );
    expect(paused.sessionRemaining, const Duration(seconds: 42));
    expect(paused.current.name, 'a');
  });
}
