import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zztimer/engine/timer_spec.dart';
import 'package:zztimer/model/chime.dart';
import 'package:zztimer/model/practice_timer.dart';
import 'package:zztimer/model/settings.dart';
import 'package:zztimer/model/timer_sequence.dart';

PracticeTimer timer(String id, {String? name, Chime? chime}) => PracticeTimer(
  id: id,
  duration: const Duration(minutes: 5),
  customName: name,
  chimeOverride: chime,
);

TimerSequence abc() => TimerSequence([timer('a'), timer('b'), timer('c')]);

String order(TimerSequence s) => s.timers.map((t) => t.id).join();

Object? roundTrip(Object? json) => jsonDecode(jsonEncode(json));

void main() {
  group('PracticeTimer', () {
    test('JSON round-trip, with and without optional fields', () {
      for (final t in [
        timer('a'),
        timer('b', name: 'Wuji', chime: Chime.threeNote),
      ]) {
        expect(PracticeTimer.fromJson(roundTrip(t.toJson())), t);
      }
    });

    test('name defaults to the duration', () {
      String name(Duration d) => PracticeTimer(id: 'a', duration: d).name;
      expect(name(const Duration(minutes: 5)), '5m Timer');
      expect(name(const Duration(minutes: 5, seconds: 10)), '5m 10s Timer');
      expect(name(const Duration(minutes: 90)), '1h 30m Timer');
      expect(name(const Duration(seconds: 45)), '45s Timer');
      expect(timer('a', name: 'Wuji').name, 'Wuji');
    });

    test('rejects a non-positive duration', () {
      expect(
        () => PracticeTimer(id: 'a', duration: Duration.zero),
        throwsArgumentError,
      );
    });

    test('create gives distinct ids', () {
      final ids = {
        for (var i = 0; i < 100; i++)
          PracticeTimer.create(duration: const Duration(minutes: 1)).id,
      };
      expect(ids, hasLength(100));
    });

    test('unknown chime id falls back to the default', () {
      final json = timer('a', chime: Chime.nit).toJson()..['chimeId'] = 'gone';
      expect(PracticeTimer.fromJson(json), timer('a'));
    });

    test('malformed JSON throws FormatException', () {
      final good = timer('a').toJson();
      for (final bad in <Object?>[
        null,
        <Object?>[],
        {...good, 'id': null},
        {...good, 'durationMs': 0},
        {...good, 'durationMs': '300000'},
        {...good, 'name': 3},
        {...good, 'chimeId': 3},
      ]) {
        expect(
          () => PracticeTimer.fromJson(bad),
          throwsFormatException,
          reason: '$bad',
        );
      }
    });
  });

  group('TimerSequence', () {
    test('JSON round-trip keeps order; empty is allowed', () {
      for (final s in [abc().move(0, 2), TimerSequence(const [])]) {
        expect(TimerSequence.fromJson(roundTrip(s.toJson())), s);
      }
    });

    test('move takes the final index, both directions', () {
      expect(order(abc().move(0, 2)), 'bca');
      expect(order(abc().move(0, 1)), 'bac');
      expect(order(abc().move(2, 0)), 'cab');
      expect(order(abc().move(1, 1)), 'abc');
    });

    test('add, update and remove leave the original alone', () {
      final s = abc();
      expect(order(s.add(timer('d'))), 'abcd');
      expect(order(s.remove('b')), 'ac');
      final updated = s.update(timer('b', name: 'Wuji'));
      expect(order(updated), 'abc');
      expect(updated.timers[1].name, 'Wuji');
      expect(s, abc());
    });

    test('rejects duplicate ids', () {
      expect(() => abc().add(timer('a')), throwsArgumentError);
      final json = {
        'timers': [timer('a').toJson(), timer('a').toJson()],
      };
      expect(() => TimerSequence.fromJson(json), throwsFormatException);
    });

    test('malformed JSON throws FormatException', () {
      for (final bad in <Object?>[null, <Object?>[], <String, Object?>{}]) {
        expect(() => TimerSequence.fromJson(bad), throwsFormatException);
      }
    });
  });

  group('Settings', () {
    test('JSON round-trip', () {
      const s = Settings(defaultChime: Chime.notify1, vibrate: false);
      expect(Settings.fromJson(roundTrip(s.toJson())), s);
    });

    test('unknown default chime id falls back, keeping the rest', () {
      expect(
        Settings.fromJson(const {'defaultChimeId': 'gone', 'vibrate': false}),
        const Settings(vibrate: false),
      );
    });

    test('malformed JSON throws FormatException', () {
      expect(() => Settings.fromJson(const {}), throwsFormatException);
    });

    test('effective chime is the override, else the default', () {
      const s = Settings(defaultChime: Chime.notify1);
      expect(s.chimeFor(timer('a')), Chime.notify1);
      expect(s.chimeFor(timer('a', chime: Chime.nit)), Chime.nit);
    });
  });

  test('chimes and defaults reach the engine types', () {
    final s = TimerSequence([
      timer('a'),
      timer('b', name: 'Wuji', chime: Chime.nit),
    ]);
    const d = Duration(minutes: 5);
    expect(
      s.toEngine(),
      Sequence(const [
        TimerSpec(id: 'a', name: '5m Timer', duration: d),
        TimerSpec(id: 'b', name: 'Wuji', duration: d, soundId: 'nit_notify'),
      ]),
    );
    expect(TimerSequence(const []).toEngine(), isNull);
    expect(
      const Settings(
        defaultChime: Chime.notify1,
        vibrate: false,
      ).toEngine().toWire(),
      {'vibrate': false, 'defaultSoundId': 'notify1'},
    );
  });

  test('chime ids are the bundled files, as Android resource names', () {
    final bundled = {
      for (final f in Directory('assets/sounds').listSync())
        if (f.path.endsWith('.ogg'))
          f.uri.pathSegments.last.replaceAll('.ogg', '').replaceAll('-', '_'),
    };
    expect({for (final c in Chime.values) c.id}, bundled);
  });
}
