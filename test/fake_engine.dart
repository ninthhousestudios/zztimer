import 'dart:async';

import 'package:zztimer/engine/session_state.dart';
import 'package:zztimer/engine/timer_engine.dart';
import 'package:zztimer/engine/timer_spec.dart';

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
