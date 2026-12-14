import 'package:flutter/material.dart';

import '../engine/session_state.dart';
import '../engine/timer_engine.dart';

/// Pause/resume, skip and stop: the same actions as the notification.
class SessionControls extends StatelessWidget {
  const SessionControls({
    super.key,
    required this.session,
    required this.engine,
  });

  final ActiveSession session;
  final TimerEngine engine;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      Expanded(
        child: switch (session) {
          Running() => FilledButton(
            style: _style,
            onPressed: engine.pause,
            child: const _Label(Icons.pause, 'Pause'),
          ),
          Paused() => FilledButton(
            style: _style,
            onPressed: engine.resume,
            child: const _Label(Icons.play_arrow, 'Resume'),
          ),
        },
      ),
      Expanded(
        child: FilledButton.tonal(
          style: _style,
          onPressed: engine.skip,
          child: const _Label(Icons.skip_next, 'Skip'),
        ),
      ),
      Expanded(
        child: FilledButton.tonal(
          style: _style,
          onPressed: engine.stop,
          child: const _Label(Icons.stop, 'Stop'),
        ),
      ),
    ],
  );

  static final _style = FilledButton.styleFrom(
    minimumSize: const Size(0, 56),
    padding: const EdgeInsets.symmetric(horizontal: 8),
  );
}

/// Shrinks to fit: three of these share the width of a small phone.
class _Label extends StatelessWidget {
  const _Label(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(spacing: 6, children: [Icon(icon, size: 20), Text(text)]),
  );
}
