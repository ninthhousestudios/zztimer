import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zztimer/engine/session_state.dart';
import 'package:zztimer/engine/timer_spec.dart';
import 'package:zztimer/main.dart';
import 'package:zztimer/model/chime.dart';
import 'package:zztimer/model/practice_timer.dart';
import 'package:zztimer/model/settings.dart';
import 'package:zztimer/model/timer_sequence.dart';
import 'package:zztimer/state/app_store.dart';
import 'package:zztimer/state/session_notifier.dart';
import 'package:zztimer/storage/timer_repository.dart';

import '../fake_engine.dart';

final wuji = PracticeTimer(
  id: 'a',
  duration: const Duration(minutes: 5, seconds: 10),
  customName: 'Wuji',
);
final post = PracticeTimer(
  id: 'b',
  duration: const Duration(minutes: 10),
  customName: 'Immortal post',
);

void main() {
  late FakeEngine engine;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    engine = FakeEngine();
  });

  /// Opens the app on a phone-sized screen with [timers] already saved.
  Future<void> open(WidgetTester tester, List<PracticeTimer> timers) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final repository = TimerRepository(prefs: SharedPreferencesAsync());
    await repository.saveSequence(TimerSequence(timers));
    final store = await AppStore.load(repository);
    final session = SessionNotifier(engine);
    addTearDown(session.dispose);
    await tester.pumpWidget(
      ZzTimerApp(store: store, engine: engine, session: session),
    );
  }

  // Read back through a new repository: what a restart would show.
  Future<List<PracticeTimer>> saved() async =>
      (await TimerRepository().loadSequence()).timers;

  testWidgets('empty list: Play all is disabled', (tester) async {
    await open(tester, []);
    await tester.tap(find.text('Play all'));
    await tester.pump();
    expect(engine.started, isEmpty);
  });

  testWidgets('add a timer with the keypad; the name follows the duration', (
    tester,
  ) async {
    await open(tester, []);
    await tester.tap(find.byTooltip('Add timer'));
    await tester.pumpAndSettle();

    // Nothing typed yet: Save does nothing.
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('New timer'), findsOneWidget);

    for (final key in ['5', '1', '0']) {
      await tester.tap(find.widgetWithText(FilledButton, key));
      await tester.pump();
    }
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('5m 10s Timer'), findsOneWidget);
    expect(find.text('5:10'), findsOneWidget);
    final timer = (await saved()).single;
    expect(timer.duration, const Duration(minutes: 5, seconds: 10));
    expect(timer.customName, isNull);
    expect(timer.chimeOverride, isNull);
  });

  testWidgets('edit name, duration and sound; the sound reaches the engine', (
    tester,
  ) async {
    await open(tester, [wuji, post]);
    await tester.tap(find.text('Wuji'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '  Standing ');
    // The first digit replaces the old 5:10.
    await tester.tap(find.widgetWithText(FilledButton, '7'));
    await tester.tap(find.widgetWithText(FilledButton, '00'));
    await tester.tap(find.text('Sound'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Three notes'));
    await tester.pumpAndSettle();
    expect(engine.commands, ['preview three_notify']);
    await tester.tapAt(const Offset(180, 20));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final edited = PracticeTimer(
      id: 'a',
      duration: const Duration(minutes: 7),
      customName: 'Standing',
      chimeOverride: Chime.threeNote,
    );
    expect(await saved(), [edited, post]);

    await tester.tap(find.byTooltip('Play this timer').first);
    await tester.pump();
    expect(engine.started.single.$1.timers, [edited.toSpec()]);
  });

  testWidgets('"Use default" clears a sound override', (tester) async {
    await open(tester, [
      PracticeTimer(
        id: 'a',
        duration: const Duration(minutes: 5),
        chimeOverride: Chime.nit,
      ),
    ]);
    await tester.tap(find.text('5m Timer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sound'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use default (Church bell)'));
    await tester.pumpAndSettle();
    expect(engine.commands, ['preview bells_2s']);
    await tester.tapAt(const Offset(180, 20));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect((await saved()).single.chimeOverride, isNull);
  });

  testWidgets('going back from the editor changes nothing', (tester) async {
    await open(tester, [wuji]);
    await tester.tap(find.text('Wuji'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '7'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(await saved(), [wuji]);
  });

  testWidgets('dragging the handle reorders, renumbers and saves', (
    tester,
  ) async {
    await open(tester, [wuji, post]);
    final drag = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.drag_handle).first),
    );
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, 35));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await tester.pumpAndSettle();

    expect(await saved(), [post, wuji]);
    expect(
      tester.getCenter(find.text('1')).dy,
      tester.getCenter(find.text('Immortal post')).dy,
    );
    expect(
      tester.getCenter(find.text('2')).dy,
      tester.getCenter(find.text('Wuji')).dy,
    );
  });

  testWidgets('delete, then undo puts the timer back in place', (tester) async {
    await open(tester, [wuji, post]);
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pumpAndSettle();
    expect(await saved(), [post]);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(await saved(), [wuji, post]);
  });

  testWidgets('card play runs that timer only; Play all runs the sequence', (
    tester,
  ) async {
    await open(tester, [wuji, post]);
    await tester.tap(find.byTooltip('Play this timer').last);
    await tester.pump();
    await tester.tap(find.text('Play all'));
    await tester.pump();
    expect(
      [for (final (sequence, _) in engine.started) sequence.timers],
      [
        [post.toSpec()],
        [wuji.toSpec(), post.toSpec()],
      ],
    );
  });

  testWidgets('settings are previewed, saved and sent to the engine', (
    tester,
  ) async {
    await open(tester, [wuji]);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.tap(find.text('Nit'));
    await tester.pumpAndSettle();
    expect(engine.commands, ['preview nit_notify']);
    const expected = Settings(defaultChime: Chime.nit, vibrate: false);
    expect(await TimerRepository().loadSettings(), expected);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Play all'));
    await tester.pump();
    final sent = engine.started.single.$2;
    expect(sent.vibrate, isFalse);
    expect(sent.defaultSoundId, 'nit_notify');
  });

  testWidgets('fits a small screen with large text', (tester) async {
    await open(tester, [
      PracticeTimer(
        id: 'a',
        duration: const Duration(hours: 12, minutes: 30),
        customName: 'A very long name that cannot fit on one line at all',
      ),
    ]);
    tester.view.physicalSize = const Size(960, 1600);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('A very long'));
    await tester.pumpAndSettle();
    expect(find.text('Edit timer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('running session', () {
    final both = Sequence([wuji.toSpec(), post.toSpec()]);

    Future<void> report(WidgetTester tester, SessionState state) async {
      engine.controller.add(state);
      // Delivers the event, builds it, then finishes the scroll. Not
      // pumpAndSettle: it would move the clock by an unknown amount.
      await tester.pump();
      await tester.pump();
      await tester.pump();
    }

    Running running(Sequence sequence, int index, Duration left) => Running(
      sequence: sequence,
      index: index,
      currentEndsAt: clock.now().add(left),
    );

    Finder inCard(String name, Finder finder) => find.descendant(
      of: find.ancestor(of: find.text(name), matching: find.byType(Card)),
      matching: finder,
    );

    double ring(WidgetTester tester, String name) =>
        tester
            .widget<CircularProgressIndicator>(
              inCard(name, find.byType(CircularProgressIndicator)),
            )
            .value ??
        -1;

    testWidgets('the current card and the header count down', (tester) async {
      await open(tester, [wuji, post]);
      await report(tester, running(both, 0, const Duration(seconds: 155)));

      expect(find.text('1/2 · 12:35 left'), findsOneWidget);
      expect(inCard('Wuji', find.text('2:35')), findsOneWidget);
      expect(ring(tester, 'Wuji'), closeTo(0.5, 0.001));
      expect(inCard('Immortal post', find.text('10:00')), findsOneWidget);
      expect(ring(tester, 'Immortal post'), 1);

      await tester.pump(const Duration(seconds: 5));
      expect(find.text('1/2 · 12:30 left'), findsOneWidget);
      expect(inCard('Wuji', find.text('2:30')), findsOneWidget);

      await report(tester, running(both, 1, const Duration(minutes: 1)));
      expect(find.text('2/2 · 1:00 left'), findsOneWidget);
      expect(inCard('Wuji', find.text('5:10')), findsOneWidget);
      expect(inCard('Immortal post', find.text('1:00')), findsOneWidget);

      await report(tester, const Idle());
      expect(find.text('Timers'), findsOneWidget);
      expect(find.text('Play all'), findsOneWidget);
    });

    testWidgets('paused: the time stands still; resume from bar or card', (
      tester,
    ) async {
      await open(tester, [wuji, post]);
      await report(
        tester,
        Paused(
          sequence: both,
          index: 0,
          currentRemaining: const Duration(seconds: 90),
        ),
      );
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('1/2 · 11:30 left'), findsOneWidget);
      expect(inCard('Wuji', find.text('1:30')), findsOneWidget);

      await tester.tap(find.text('Resume'));
      await tester.tap(inCard('Wuji', find.byTooltip('Resume')));
      expect(engine.commands, ['resume', 'resume']);
    });

    testWidgets('pause, skip and stop', (tester) async {
      await open(tester, [wuji, post]);
      await report(tester, running(both, 0, const Duration(minutes: 1)));
      await tester.tap(find.text('Pause'));
      await tester.tap(inCard('Wuji', find.byTooltip('Pause')));
      await tester.tap(find.text('Skip'));
      await tester.tap(find.text('Stop'));
      expect(engine.commands, ['pause', 'pause', 'skip', 'stop']);
    });

    testWidgets('editing, deleting, adding and reordering are locked', (
      tester,
    ) async {
      await open(tester, [wuji, post]);
      await report(tester, running(both, 0, const Duration(minutes: 4)));
      // The add button animates out.
      await tester.pump(const Duration(seconds: 1));
      expect(find.byTooltip('Add timer'), findsNothing);
      expect(find.byTooltip('Settings'), findsNothing);

      await tester.tap(find.text('Wuji'));
      await tester.tap(find.byTooltip('Delete').first);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Edit timer'), findsNothing);

      final drag = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.drag_handle).first),
      );
      for (var i = 0; i < 10; i++) {
        await drag.moveBy(const Offset(0, 35));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await drag.up();
      await tester.pump(const Duration(seconds: 1));
      expect(await saved(), [wuji, post]);
    });

    testWidgets('starting a session takes away a pending Undo', (tester) async {
      await open(tester, [wuji, post]);
      await tester.tap(find.byTooltip('Delete').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Play all'));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets("another card's play button asks before replacing", (
      tester,
    ) async {
      await open(tester, [wuji, post]);
      await report(tester, running(both, 0, const Duration(minutes: 4)));
      final play = inCard('Immortal post', find.byTooltip('Play this timer'));

      await tester.tap(play);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(AlertDialog), findsNothing);
      expect(engine.started, isEmpty);

      await tester.tap(play);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Replace'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(engine.started.single.$1.timers, [post.toSpec()]);
    });

    testWidgets('only the running one of two identical timers is current', (
      tester,
    ) async {
      const five = Duration(minutes: 5);
      final twins = [
        PracticeTimer(id: 'x', duration: five),
        PracticeTimer(id: 'y', duration: five),
      ];
      await open(tester, twins);
      await report(
        tester,
        running(Sequence([twins[1].toSpec()]), 0, const Duration(minutes: 1)),
      );
      expect(find.text('1:00'), findsOneWidget);
      expect(
        tester.getCenter(find.text('1:00')).dy,
        greaterThan(tester.getCenter(find.text('5:00')).dy),
      );
    });

    testWidgets('shows the right time as soon as the app is visible again', (
      tester,
    ) async {
      await open(tester, [wuji, post]);
      await report(tester, running(both, 0, const Duration(minutes: 4)));
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump(const Duration(minutes: 1));
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(inCard('Wuji', find.text('3:00')), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(inCard('Wuji', find.text('2:59')), findsOneWidget);
    });

    testWidgets('scrolls to the current card', (tester) async {
      final many = [
        for (var i = 1; i <= 8; i++)
          PracticeTimer(
            id: '$i',
            duration: const Duration(minutes: 5),
            customName: 'Pose $i',
          ),
      ];
      final sequence = Sequence(many.map((t) => t.toSpec()));
      await open(tester, many);
      for (final index in [6, 1]) {
        await report(
          tester,
          running(sequence, index, const Duration(minutes: 4)),
        );
        await tester.pump(const Duration(seconds: 1));
        final card = tester.getRect(
          find.ancestor(
            of: find.text('Pose ${index + 1}'),
            matching: find.byType(Card),
          ),
        );
        final list = tester.getRect(find.byType(ReorderableListView));
        expect(card.top, greaterThanOrEqualTo(list.top));
        expect(card.bottom, lessThanOrEqualTo(list.bottom));
      }
    });

    testWidgets('fits a small screen with large text', (tester) async {
      await open(tester, [wuji, post]);
      tester.view.physicalSize = const Size(960, 1600);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await report(tester, running(both, 0, const Duration(minutes: 4)));
      expect(tester.takeException(), isNull);
    });
  });
}
