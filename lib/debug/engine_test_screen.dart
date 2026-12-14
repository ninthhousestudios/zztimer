import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../engine/session_state.dart';
import '../engine/timer_engine.dart';
import '../engine/timer_spec.dart';
import '../model/chime.dart';
import '../ui/format.dart';
import '../ui/now_builder.dart';

/// A preset sequence for driving the engine by hand.
@immutable
final class Preset {
  const Preset(this.label, this.timers);

  final String label;
  final List<TimerSpec> timers;
}

final presets = [
  const Preset('3 × 0:05', [
    TimerSpec(id: 'One', name: 'One', duration: Duration(seconds: 5)),
    TimerSpec(id: 'Two', name: 'Two', duration: Duration(seconds: 5)),
    TimerSpec(id: 'Three', name: 'Three', duration: Duration(seconds: 5)),
  ]),
  const Preset('3 × 0:30', [
    TimerSpec(id: 'One', name: 'One', duration: Duration(seconds: 30)),
    TimerSpec(id: 'Two', name: 'Two', duration: Duration(seconds: 30)),
    TimerSpec(id: 'Three', name: 'Three', duration: Duration(seconds: 30)),
  ]),
  const Preset('2 × 5:10', [
    TimerSpec(
      id: 'Wuji',
      name: 'Wuji',
      duration: Duration(minutes: 5, seconds: 10),
    ),
    TimerSpec(
      id: 'Immortal post',
      name: 'Immortal post',
      duration: Duration(minutes: 5, seconds: 10),
    ),
  ]),
  // Every chime as a timer override, whatever the default is.
  Preset('Each chime, 0:20', [
    for (final chime in Chime.values)
      TimerSpec(
        id: chime.id,
        name: chime.id,
        duration: const Duration(seconds: 20),
        soundId: chime.id,
      ),
  ]),
];

/// Bare-bones screen for testing the engine on a device, with short presets.
/// Debug builds only, see the list screen's menu. Not part of the v1 UI.
class EngineTestScreen extends StatefulWidget {
  const EngineTestScreen({
    super.key,
    required this.engine,
    required this.session,
  });

  final TimerEngine engine;
  final ValueListenable<SessionState> session;

  @override
  State<EngineTestScreen> createState() => _EngineTestScreenState();
}

class _EngineTestScreenState extends State<EngineTestScreen> {
  bool _vibrate = true;
  Chime _chime = Chime.bells;

  Future<void> _start(Preset preset) async {
    final messenger = ScaffoldMessenger.of(context);
    await widget.engine.requestNotificationPermission();
    final result = await widget.engine.start(
      Sequence(preset.timers),
      SessionSettings(vibrate: _vibrate, defaultSoundId: _chime.id),
    );
    switch (result) {
      case Started():
        break;
      case ExactAlarmDenied():
        messenger.showSnackBar(
          const SnackBar(content: Text('Exact alarms are not allowed.')),
        );
    }
  }

  Future<void> _pickChime(Chime chime) {
    setState(() => _chime = chime);
    return widget.engine.previewChime(chime.id);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.session,
    builder: (context, state, _) => _screen(context, state),
  );

  Widget _screen(BuildContext context, SessionState state) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Engine test')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          NowBuilder(
            ticking: state is Running,
            builder: (context, now) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _status(state, now, text),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              switch (state) {
                Paused() => FilledButton(
                  onPressed: widget.engine.resume,
                  child: const Text('Resume'),
                ),
                _ => FilledButton(
                  onPressed: state is Running ? widget.engine.pause : null,
                  child: const Text('Pause'),
                ),
              },
              OutlinedButton(
                onPressed: state is ActiveSession ? widget.engine.skip : null,
                child: const Text('Skip'),
              ),
              OutlinedButton(
                onPressed: state is ActiveSession ? widget.engine.stop : null,
                child: const Text('Stop'),
              ),
            ],
          ),
          const Divider(height: 32),
          SwitchListTile(
            title: const Text('Vibrate'),
            value: _vibrate,
            onChanged: (v) => setState(() => _vibrate = v),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final chime in Chime.values)
                ChoiceChip(
                  label: Text(chime.id),
                  selected: chime == _chime,
                  onSelected: (_) => _pickChime(chime),
                ),
            ],
          ),
          for (final preset in presets)
            ListTile(
              title: Text(preset.label),
              trailing: const Icon(Icons.play_arrow),
              onTap: () => _start(preset),
            ),
        ],
      ),
    );
  }

  List<Widget> _status(SessionState state, DateTime now, TextTheme text) =>
      switch (state) {
        Idle() => [Text('Idle', style: text.headlineMedium)],
        Running() => [
          Text(_position(state), style: text.titleLarge),
          Text(
            formatRemaining(state.currentRemaining(now)),
            style: text.displayLarge,
          ),
          Text('Session ${formatRemaining(state.sessionRemaining(now))}'),
        ],
        Paused() => [
          Text('${_position(state)} · paused', style: text.titleLarge),
          Text(
            formatRemaining(state.currentRemaining),
            style: text.displayLarge,
          ),
          Text('Session ${formatRemaining(state.sessionRemaining)}'),
        ],
      };

  static String _position(ActiveSession s) =>
      '${s.index + 1}/${s.sequence.length} · ${s.current.name}';
}
