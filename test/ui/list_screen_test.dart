import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zztimer/main.dart';
import 'package:zztimer/model/chime.dart';
import 'package:zztimer/model/practice_timer.dart';
import 'package:zztimer/model/settings.dart';
import 'package:zztimer/model/timer_sequence.dart';
import 'package:zztimer/state/app_store.dart';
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
    await tester.pumpWidget(ZzTimerApp(store: store, engine: engine));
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
}
