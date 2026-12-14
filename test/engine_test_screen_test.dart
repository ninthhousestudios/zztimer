import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zztimer/engine/session_state.dart';
import 'package:zztimer/engine/timer_engine.dart';
import 'package:zztimer/engine/timer_spec.dart';
import 'package:zztimer/main.dart';

final class FakeEngine implements TimerEngine {
  final controller = StreamController<SessionState>.broadcast();
  final started = <(Sequence, SessionSettings)>[];
  final commands = <String>[];

  @override
  Stream<SessionState> get states => controller.stream;

  @override
  Future<StartResult> start(Sequence sequence, SessionSettings settings) async {
    started.add((sequence, settings));
    return const Started();
  }

  @override
  Future<void> pause() async => commands.add('pause');

  @override
  Future<void> resume() async => commands.add('resume');

  @override
  Future<void> skip() async => commands.add('skip');

  @override
  Future<void> stop() async => commands.add('stop');

  @override
  Future<void> previewChime(String soundId) async =>
      commands.add('preview $soundId');

  @override
  Future<bool> requestNotificationPermission() async => true;
}

void main() {
  testWidgets('preset starts the engine with the vibrate setting', (
    tester,
  ) async {
    final engine = FakeEngine();
    await tester.pumpWidget(ZzTimerApp(engine: engine));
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
    await tester.pumpWidget(ZzTimerApp(engine: engine));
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
    await tester.pumpWidget(ZzTimerApp(engine: engine));
    engine.controller.add(
      Paused(
        sequence: Sequence(presets[1].timers),
        index: 1,
        currentRemaining: const Duration(seconds: 12, milliseconds: 300),
      ),
    );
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
