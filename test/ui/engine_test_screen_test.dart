import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zztimer/engine/session_state.dart';
import 'package:zztimer/engine/timer_spec.dart';
import 'package:zztimer/state/session_notifier.dart';
import 'package:zztimer/debug/engine_test_screen.dart';

import '../fake_engine.dart';

SessionNotifier sessionOf(FakeEngine engine) {
  final session = SessionNotifier(engine);
  addTearDown(session.dispose);
  return session;
}

void main() {
  testWidgets('preset starts the engine with the vibrate setting', (
    tester,
  ) async {
    final engine = FakeEngine();
    await tester.pumpWidget(
      MaterialApp(
        home: EngineTestScreen(engine: engine, session: sessionOf(engine)),
      ),
    );
    expect(find.text('Idle'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.tap(find.text('3 × 0:30'));
    await tester.pump();

    final (sequence, settings) = engine.started.single;
    expect(sequence.length, 3);
    expect(sequence.timers.first.duration, const Duration(seconds: 30));
    expect(settings.vibrate, isFalse);
  });

  testWidgets('picking a chime previews it and sets the default', (
    tester,
  ) async {
    final engine = FakeEngine();
    await tester.pumpWidget(
      MaterialApp(
        home: EngineTestScreen(engine: engine, session: sessionOf(engine)),
      ),
    );
    await tester.tap(find.text('nit_notify'));
    await tester.pump();
    expect(engine.commands, ['preview nit_notify']);
    expect(engine.started, isEmpty);

    await tester.tap(find.text('3 × 0:30'));
    await tester.pump();
    expect(engine.started.single.$2.defaultSoundId, 'nit_notify');
  });

  testWidgets('renders paused state and sends commands', (tester) async {
    final engine = FakeEngine();
    await tester.pumpWidget(
      MaterialApp(
        home: EngineTestScreen(engine: engine, session: sessionOf(engine)),
      ),
    );
    engine.controller.add(
      Paused(
        sequence: Sequence(presets[1].timers),
        index: 1,
        currentRemaining: const Duration(seconds: 12, milliseconds: 300),
      ),
    );
    // One pump delivers the stream event, the next builds it.
    await tester.pump();
    await tester.pump();

    expect(find.text('2/3 · Two · paused'), findsOneWidget);
    expect(find.text('0:13'), findsOneWidget);
    expect(find.text('Session 0:43'), findsOneWidget);

    await tester.tap(find.text('Resume'));
    await tester.tap(find.text('Skip'));
    await tester.tap(find.text('Stop'));
    expect(engine.commands, ['resume', 'skip', 'stop']);
  });
}
