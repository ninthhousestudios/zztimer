import 'dart:async';

import 'package:flutter/material.dart';

import 'engine/session_state.dart';
import 'engine/timer_engine.dart';
import 'engine/timer_spec.dart';
import 'model/chime.dart';

void main() {
  runApp(ZzTimerApp(engine: ChannelTimerEngine()));
}

class ZzTimerApp extends StatelessWidget {
  const ZzTimerApp({super.key, required this.engine});

  final TimerEngine engine;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'zztimer',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.teal,
        brightness: Brightness.dark,
      ),
    ),
    home: EngineTestScreen(engine: engine),
  );
}

/// A preset sequence for driving the engine spike.
@immutable
final class Preset {
  const Preset(this.label, this.timers);

  final String label;
  final List<TimerSpec> timers;
}

final presets = [
  const Preset('3 × 0:05', [
    TimerSpec(name: 'One', duration: Duration(seconds: 5)),
    TimerSpec(name: 'Two', duration: Duration(seconds: 5)),
    TimerSpec(name: 'Three', duration: Duration(seconds: 5)),
  ]),
  const Preset('3 × 0:30', [
    TimerSpec(name: 'One', duration: Duration(seconds: 30)),
    TimerSpec(name: 'Two', duration: Duration(seconds: 30)),
    TimerSpec(name: 'Three', duration: Duration(seconds: 30)),
  ]),
  const Preset('2 × 5:10', [
    TimerSpec(name: 'Wuji', duration: Duration(minutes: 5, seconds: 10)),
    TimerSpec(
      name: 'Immortal post',
      duration: Duration(minutes: 5, seconds: 10),
    ),
  ]),
  // Every chime as a timer override, whatever the default is.
  Preset('Each chime, 0:20', [
    for (final chime in Chime.values)
      TimerSpec(
        name: chime.id,
        duration: const Duration(seconds: 20),
        soundId: chime.id,
      ),
  ]),
];

/// Bare-bones screen for the engine spike (zztimer/1). Not the v1 UI.
class EngineTestScreen extends StatefulWidget {
  const EngineTestScreen({super.key, required this.engine});

  final TimerEngine engine;

  @override
  State<EngineTestScreen> createState() => _EngineTestScreenState();
}

class _EngineTestScreenState extends State<EngineTestScreen> {
  SessionState _state = const Idle();
  bool _vibrate = true;
  Chime _chime = Chime.bells;
  StreamSubscription<SessionState>? _sub;

  /// Repaint only. Remaining time is always computed from the absolute end
  /// time in [_state]; this timer never advances anything.
  Timer? _repaint;

  @override
  void initState() {
    super.initState();
    _sub = widget.engine.states.listen(_onState);
  }

  @override
  void dispose() {
    _repaint?.cancel();
    unawaited(_sub?.cancel());
    super.dispose();
  }

  void _onState(SessionState state) {
    setState(() => _state = state);
    _repaint?.cancel();
    _repaint = state is Running
        ? Timer.periodic(
            const Duration(milliseconds: 200),
            (_) => setState(() {}),
          )
        : null;
  }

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
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: const Text('zztimer engine spike')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ..._status(_state, now, text),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              switch (_state) {
                Paused() => FilledButton(
                  onPressed: widget.engine.resume,
                  child: const Text('Resume'),
                ),
                _ => FilledButton(
                  onPressed: _state is Running ? widget.engine.pause : null,
                  child: const Text('Pause'),
                ),
              },
              OutlinedButton(
                onPressed: _state is ActiveSession ? widget.engine.skip : null,
                child: const Text('Skip'),
              ),
              OutlinedButton(
                onPressed: _state is ActiveSession ? widget.engine.stop : null,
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

/// m:ss, rounding up so 0:00 shows only at the boundary itself.
String formatRemaining(Duration d) {
  final total = (d.inMilliseconds + 999) ~/ 1000;
  return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
}
