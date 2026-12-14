import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zztimer/model/chime.dart';
import 'package:zztimer/model/practice_timer.dart';
import 'package:zztimer/model/settings.dart';
import 'package:zztimer/model/timer_sequence.dart';
import 'package:zztimer/storage/timer_repository.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('first run: empty sequence, default settings', () async {
    final repo = TimerRepository();
    expect((await repo.loadSequence()).timers, isEmpty);
    expect(await repo.loadSettings(), const Settings());
  });

  test('a new repository loads what was saved', () async {
    final sequence = TimerSequence([
      PracticeTimer.create(duration: const Duration(minutes: 5)),
      PracticeTimer.create(
        duration: const Duration(seconds: 10),
        customName: 'Transition',
        chimeOverride: Chime.nit,
      ),
    ]).move(0, 1);
    const settings = Settings(defaultChime: Chime.threeNote, vibrate: false);
    final repo = TimerRepository();
    await repo.saveSequence(sequence);
    await repo.saveSettings(settings);

    final reopened = TimerRepository();
    expect(await reopened.loadSequence(), sequence);
    expect(await reopened.loadSettings(), settings);
  });

  testWidgets('unreadable data loads defaults, reports, stays on disk', (
    tester,
  ) async {
    final prefs = SharedPreferencesAsync();
    final repo = TimerRepository(prefs: prefs);
    for (final bad in ['not json', '{"timers": 3}']) {
      await prefs.setString(TimerRepository.sequenceKey, bad);
      expect((await repo.loadSequence()).timers, isEmpty);
      expect(tester.takeException(), isFormatException);
      expect(await prefs.getString(TimerRepository.sequenceKey), bad);
    }
  });
}
