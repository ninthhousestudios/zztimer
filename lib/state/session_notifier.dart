import 'dart:async';

import 'package:flutter/foundation.dart';

import '../engine/session_state.dart';
import '../engine/timer_engine.dart';

/// The engine's latest session state. The app's one subscription to
/// [TimerEngine.states], which reports the current state only to its first
/// listener: anything on screen reads it from here instead.
///
/// Idle until the engine's first report, right after startup.
final class SessionNotifier extends ValueNotifier<SessionState> {
  SessionNotifier(TimerEngine engine) : super(const Idle()) {
    _subscription = engine.states.listen((state) => value = state);
  }

  late final StreamSubscription<SessionState> _subscription;

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
