import 'package:flutter/services.dart';

import 'session_state.dart';
import 'timer_spec.dart';

/// Outcome of [TimerEngine.start]. Expected failures are values, not throws.
sealed class StartResult {
  const StartResult();
}

final class Started extends StartResult {
  const Started();
}

/// Android 12/12L only: SCHEDULE_EXACT_ALARM revoked by the user. On 13+ the
/// app holds USE_EXACT_ALARM, which can't be revoked.
final class ExactAlarmDenied extends StartResult {
  const ExactAlarmDenied();
}

/// Dart's view of the native engine. Kotlin owns scheduling, playback and
/// session state; this interface sends commands and observes state.
///
/// pause/resume/skip/stop are idempotent: a command that doesn't apply to the
/// current state (pause while paused, skip while idle) is a no-op, because
/// the app and the notification can race.
abstract interface class TimerEngine {
  /// Broadcast. The native side sends the current state when the first
  /// listener subscribes, then every change; listen once, early, and keep
  /// the subscription.
  Stream<SessionState> get states;

  /// Replaces any running session.
  Future<StartResult> start(Sequence sequence, SessionSettings settings);

  Future<void> pause();

  Future<void> resume();

  /// Ends the current timer early, without a chime. Skipping the last timer
  /// ends the session.
  Future<void> skip();

  Future<void> stop();

  /// Plays one chime once, without vibration, on the alarm stream. Doesn't
  /// start or change a session. A new preview replaces the previous one; a
  /// session's own chime cuts it off.
  Future<void> previewChime(String soundId);

  /// Android 13+: asks for POST_NOTIFICATIONS. Returns whether it's granted.
  /// A denial doesn't block a session: the chime still fires, only the
  /// notification controls are hidden.
  Future<bool> requestNotificationPermission();
}

/// [TimerEngine] over the `studio.ninthhouse.zztimer/engine` method channel
/// and `studio.ninthhouse.zztimer/session` event channel.
final class ChannelTimerEngine implements TimerEngine {
  ChannelTimerEngine({
    this._methods = const MethodChannel(methodChannelName),
    this._events = const EventChannel(eventChannelName),
  });

  static const methodChannelName = 'studio.ninthhouse.zztimer/engine';
  static const eventChannelName = 'studio.ninthhouse.zztimer/session';

  final MethodChannel _methods;
  final EventChannel _events;

  @override
  late final Stream<SessionState> states = _events.receiveBroadcastStream().map(
    (event) => switch (event) {
      final Map<Object?, Object?> wire => SessionState.fromWire(wire),
      _ => throw StateError('invariant: session event is a map, got $event'),
    },
  );

  @override
  Future<StartResult> start(Sequence sequence, SessionSettings settings) async {
    final reply = await _methods.invokeMethod<String>('start', {
      'sequence': sequence.toWire(),
      'settings': settings.toWire(),
    });
    return switch (reply) {
      'started' => const Started(),
      'exactAlarmDenied' => const ExactAlarmDenied(),
      _ => throw StateError('invariant: unknown start reply $reply'),
    };
  }

  @override
  Future<void> pause() => _methods.invokeMethod<void>('pause');

  @override
  Future<void> resume() => _methods.invokeMethod<void>('resume');

  @override
  Future<void> skip() => _methods.invokeMethod<void>('skip');

  @override
  Future<void> stop() => _methods.invokeMethod<void>('stop');

  @override
  Future<void> previewChime(String soundId) =>
      _methods.invokeMethod<void>('previewChime', {'soundId': soundId});

  @override
  Future<bool> requestNotificationPermission() async =>
      await _methods.invokeMethod<bool>('requestNotificationPermission') ??
      false;
}
