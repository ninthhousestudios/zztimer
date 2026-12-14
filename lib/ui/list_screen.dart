import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../debug/engine_test_screen.dart';
import '../engine/timer_engine.dart';
import '../engine/timer_spec.dart';
import '../model/practice_timer.dart';
import '../state/app_store.dart';
import 'edit_screen.dart';
import 'settings_screen.dart';
import 'timer_card.dart';

/// The home screen: the ordered timers, and "Play all".
class ListScreen extends StatelessWidget {
  const ListScreen({super.key, required this.store, required this.engine});

  final AppStore store;
  final TimerEngine engine;

  Future<void> _play(BuildContext context, Sequence sequence) async {
    final messenger = ScaffoldMessenger.of(context);
    await engine.requestNotificationPermission();
    final result = await engine.start(sequence, store.settings.toEngine());
    switch (result) {
      case Started():
        break;
      case ExactAlarmDenied():
        messenger.showSnackBar(
          const SnackBar(
            content: Text(
              'Allow "Alarms & reminders" for zztimer in system settings, '
              "or the chime can't play on time.",
            ),
          ),
        );
    }
  }

  Future<void> _add(BuildContext context) async {
    final timer = await _openEditor(context);
    if (timer != null) store.sequence = store.sequence.add(timer);
  }

  Future<void> _edit(BuildContext context, PracticeTimer timer) async {
    final edited = await _openEditor(context, timer);
    if (edited != null) store.sequence = store.sequence.update(edited);
  }

  Future<PracticeTimer?> _openEditor(
    BuildContext context, [
    PracticeTimer? timer,
  ]) => Navigator.of(context).push(
    MaterialPageRoute<PracticeTimer>(
      builder: (_) => EditScreen(
        engine: engine,
        defaultChime: store.settings.defaultChime,
        timer: timer,
      ),
    ),
  );

  void _delete(BuildContext context, int index, PracticeTimer timer) {
    store.sequence = store.sequence.remove(timer.id);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('Deleted ${timer.name}'),
          // With an action, a snack bar otherwise stays until dismissed.
          persist: false,
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () =>
                store.sequence = store.sequence.insert(index, timer),
          ),
        ),
      );
  }

  void _push(BuildContext context, Widget screen) => unawaited(
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen)),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final timers = store.sequence.timers;
      final all = store.sequence.toEngine();
      return Scaffold(
        appBar: AppBar(
          title: const Text('Timers'),
          actions: [
            if (kDebugMode)
              IconButton(
                icon: const Icon(Icons.bug_report_outlined),
                tooltip: 'Engine test',
                onPressed: () =>
                    _push(context, EngineTestScreen(engine: engine)),
              ),
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: 'Settings',
              onPressed: () =>
                  _push(context, SettingsScreen(store: store, engine: engine)),
            ),
          ],
        ),
        body: timers.isEmpty
            ? const Center(child: Text('No timers yet. Tap + to add one.'))
            : ReorderableListView.builder(
                // Room to scroll the last card clear of the add button.
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
                buildDefaultDragHandles: false,
                itemCount: timers.length,
                onReorderItem: (from, to) =>
                    store.sequence = store.sequence.move(from, to),
                itemBuilder: (context, index) {
                  final timer = timers[index];
                  return TimerCard(
                    key: ValueKey(timer.id),
                    index: index,
                    timer: timer,
                    onPlay: () => _play(context, Sequence([timer.toSpec()])),
                    onEdit: () => _edit(context, timer),
                    onDelete: () => _delete(context, index, timer),
                  );
                },
              ),
        floatingActionButton: FloatingActionButton(
          tooltip: 'Add timer',
          onPressed: () => _add(context),
          child: const Icon(Icons.add),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.all(12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: all == null ? null : () => _play(context, all),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Play all'),
          ),
        ),
      );
    },
  );
}
