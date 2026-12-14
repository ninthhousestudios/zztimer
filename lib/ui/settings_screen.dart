import 'package:flutter/material.dart';

import '../engine/timer_engine.dart';
import '../state/app_store.dart';
import 'chime_options.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store, required this.engine});

  final AppStore store;
  final TimerEngine engine;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final settings = store.settings;
        return ListView(
          children: [
            SwitchListTile(
              title: const Text('Vibrate'),
              subtitle: const Text('When a timer ends'),
              value: settings.vibrate,
              onChanged: (vibrate) =>
                  store.settings = store.settings.copyWith(vibrate: vibrate),
            ),
            const Divider(),
            const ListTile(
              title: Text('Default sound'),
              subtitle: Text('Tap to hear it. Plays at the alarm volume.'),
            ),
            ChimeOptions(
              engine: engine,
              selected: settings.defaultChime,
              onSelected: (chime) =>
                  store.settings = store.settings.copyWith(defaultChime: chime),
            ),
          ],
        );
      },
    ),
  );
}
