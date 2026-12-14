import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../debug/engine_test_screen.dart';
import '../engine/session_state.dart';
import '../engine/timer_engine.dart';
import '../engine/timer_spec.dart';
import '../model/practice_timer.dart';
import '../state/app_store.dart';
import 'edit_screen.dart';
import 'format.dart';
import 'now_builder.dart';
import 'session_controls.dart';
import 'settings_screen.dart';
import 'timer_card.dart';

/// The home screen: the ordered timers and "Play all", or the running session.
class ListScreen extends StatefulWidget {
  const ListScreen({
    super.key,
    required this.store,
    required this.engine,
    required this.session,
  });

  final AppStore store;
  final TimerEngine engine;
  final ValueListenable<SessionState> session;

  @override
  State<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends State<ListScreen> {
  // The bottom leaves room to scroll the last card clear of the add button.
  static const _listPadding = EdgeInsets.fromLTRB(8, 8, 8, 88);

  final _scroll = ScrollController();
  String? _currentId;

  AppStore get _store => widget.store;
  TimerEngine get _engine => widget.engine;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_followCurrent);
    _followCurrent();
  }

  @override
  void dispose() {
    widget.session.removeListener(_followCurrent);
    _scroll.dispose();
    super.dispose();
  }

  /// Scrolls to the current card whenever another timer becomes current.
  void _followCurrent() {
    final id = switch (widget.session.value) {
      Idle() => null,
      final ActiveSession active => active.current.id,
    };
    if (id == _currentId) return;
    _currentId = id;
    if (id == null) return;
    // After the frame: the list may not be laid out yet.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _scrollTo(id))
      ..ensureVisualUpdate();
  }

  void _scrollTo(String id) {
    final timers = _store.sequence.timers;
    final index = timers.indexWhere((t) => t.id == id);
    if (index < 0 || !mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    // Cards are all the same height, and a far one isn't built, so compute
    // its place instead of measuring it.
    final content = position.maxScrollExtent + position.viewportDimension;
    final card = (content - _listPadding.vertical) / timers.length;
    final centered =
        _listPadding.top +
        card * (index + 0.5) -
        position.viewportDimension / 2;
    unawaited(
      _scroll.animateTo(
        centered.clamp(0, position.maxScrollExtent),
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      ),
    );
  }

  Future<void> _play(Sequence sequence) async {
    // Clearing also takes away a pending Undo, which would change the list
    // under the running session.
    final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
    await _engine.requestNotificationPermission();
    final result = await _engine.start(sequence, _store.settings.toEngine());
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

  /// The button in [timer]'s ring.
  Future<void> _onCardButton(PracticeTimer timer) async {
    switch (widget.session.value) {
      case Running(:final current) when current.id == timer.id:
        await _engine.pause();
      case Paused(:final current) when current.id == timer.id:
        await _engine.resume();
      case ActiveSession():
        if (await _confirmReplace(timer) && mounted) {
          await _play(Sequence([timer.toSpec()]));
        }
      case Idle():
        await _play(Sequence([timer.toSpec()]));
    }
  }

  Future<bool> _confirmReplace(PracticeTimer timer) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Replace the running session?'),
          content: Text('This stops it and starts ${timer.name}.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Replace'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _add(BuildContext context) async {
    final timer = await _openEditor(context);
    if (timer != null) _store.sequence = _store.sequence.add(timer);
  }

  Future<void> _edit(BuildContext context, PracticeTimer timer) async {
    final edited = await _openEditor(context, timer);
    if (edited != null) _store.sequence = _store.sequence.update(edited);
  }

  Future<PracticeTimer?> _openEditor(
    BuildContext context, [
    PracticeTimer? timer,
  ]) => Navigator.of(context).push(
    MaterialPageRoute<PracticeTimer>(
      builder: (_) => EditScreen(
        engine: _engine,
        defaultChime: _store.settings.defaultChime,
        timer: timer,
      ),
    ),
  );

  void _delete(BuildContext context, int index, PracticeTimer timer) {
    _store.sequence = _store.sequence.remove(timer.id);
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
                _store.sequence = _store.sequence.insert(index, timer),
          ),
        ),
      );
  }

  void _push(BuildContext context, Widget screen) => unawaited(
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen)),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_store, widget.session]),
    builder: (context, _) {
      final timers = _store.sequence.timers;
      final all = _store.sequence.toEngine();
      final active = switch (widget.session.value) {
        Idle() => null,
        final ActiveSession active => active,
      };
      return Scaffold(
        appBar: AppBar(
          title: active == null ? const Text('Timers') : _SessionTitle(active),
          actions: [
            if (kDebugMode)
              IconButton(
                icon: const Icon(Icons.bug_report_outlined),
                tooltip: 'Engine test',
                onPressed: () => _push(
                  context,
                  EngineTestScreen(engine: _engine, session: widget.session),
                ),
              ),
            // A running session keeps the settings it started with, so
            // changing them now would look broken.
            if (active == null)
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: 'Settings',
                onPressed: () => _push(
                  context,
                  SettingsScreen(store: _store, engine: _engine),
                ),
              ),
          ],
        ),
        body: timers.isEmpty
            ? const Center(child: Text('No timers yet. Tap + to add one.'))
            : ReorderableListView.builder(
                scrollController: _scroll,
                padding: _listPadding,
                buildDefaultDragHandles: false,
                itemCount: timers.length,
                onReorderItem: (from, to) =>
                    _store.sequence = _store.sequence.move(from, to),
                itemBuilder: (context, index) {
                  final timer = timers[index];
                  return TimerCard(
                    key: ValueKey(timer.id),
                    index: index,
                    timer: timer,
                    session: active?.current.id == timer.id ? active : null,
                    locked: active != null,
                    onPlay: () => _onCardButton(timer),
                    onEdit: () => _edit(context, timer),
                    onDelete: () => _delete(context, index, timer),
                  );
                },
              ),
        floatingActionButton: active == null
            ? FloatingActionButton(
                tooltip: 'Add timer',
                onPressed: () => _add(context),
                child: const Icon(Icons.add),
              )
            : null,
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.all(12),
          child: active == null
              ? FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                  onPressed: all == null ? null : () => _play(all),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Play all'),
                )
              : SessionControls(session: active, engine: _engine),
        ),
      );
    },
  );
}

/// "2/3 · 9:41 left", in place of the screen title.
class _SessionTitle extends StatelessWidget {
  const _SessionTitle(this.session);

  final ActiveSession session;

  @override
  Widget build(BuildContext context) => NowBuilder(
    ticking: session is Running,
    builder: (context, now) {
      final left = switch (session) {
        final Running running => running.sessionRemaining(now),
        final Paused paused => paused.sessionRemaining,
      };
      return Text(
        '${session.index + 1}/${session.sequence.length} · '
        '${formatRemaining(left)} left',
        style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
      );
    },
  );
}
