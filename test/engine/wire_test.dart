import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zztimer/engine/session_state.dart';
import 'package:zztimer/engine/timer_spec.dart';

/// Contract tests against the fixtures shared with the Kotlin suite
/// (android/app/src/test/.../WireTest.kt).
Object? fixture(String name) =>
    jsonDecode(File('test/fixtures/engine/$name').readAsStringSync());

Map<Object?, Object?> fixtureMap(String name) => switch (fixture(name)) {
  final Map<Object?, Object?> m => m,
  final other => throw StateError('fixture $name is not an object: $other'),
};

final sequence = Sequence(const [
  TimerSpec(id: 't1', name: 'Wuji', duration: Duration(milliseconds: 310000)),
  TimerSpec(
    id: 't2',
    name: 'Immortal post',
    duration: Duration(milliseconds: 310000),
    soundId: 'bowl',
  ),
]);

void main() {
  test('encodes start arguments for Kotlin', () {
    const settings = SessionSettings(vibrate: true);
    expect({
      'sequence': sequence.toWire(),
      'settings': settings.toWire(),
    }, fixture('start_args.json'));
  });

  test('decodes states from Kotlin', () {
    expect(
      SessionState.fromWire(fixtureMap('running_state.json')),
      Running(
        sequence: sequence,
        index: 1,
        currentEndsAt: DateTime.fromMillisecondsSinceEpoch(1797011001688),
      ),
    );
    expect(
      SessionState.fromWire(fixtureMap('paused_state.json')),
      Paused(
        sequence: sequence,
        index: 0,
        currentRemaining: const Duration(milliseconds: 125500),
      ),
    );
    expect(SessionState.fromWire(fixtureMap('idle_state.json')), const Idle());
  });

  test('malformed state is a contract bug', () {
    expect(
      () => SessionState.fromWire(const {'kind': 'running'}),
      throwsStateError,
    );
    final badIndex = fixtureMap('running_state.json')..['index'] = 2;
    expect(() => SessionState.fromWire(badIndex), throwsStateError);
    final badKind = fixtureMap('running_state.json')..['kind'] = 'paused';
    expect(() => SessionState.fromWire(badKind), throwsStateError);
  });
}
