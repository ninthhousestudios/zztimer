import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/practice_timer.dart';
import '../model/settings.dart';
import '../model/timer_sequence.dart';

/// Loads and saves the sequence and settings as JSON strings.
///
/// Missing data (first run) loads as defaults. So does unreadable data, which
/// is also reported through [FlutterError.reportError]: the app has to open.
/// The unreadable value stays on disk until the next save.
final class TimerRepository {
  TimerRepository({SharedPreferencesAsync? prefs})
    : _prefs = prefs ?? SharedPreferencesAsync();

  static const sequenceKey = 'sequence';
  static const settingsKey = 'settings';

  final SharedPreferencesAsync _prefs;

  Future<TimerSequence> loadSequence() =>
      _load(sequenceKey, TimerSequence.fromJson, _firstRunSequence);

  Future<void> saveSequence(TimerSequence sequence) =>
      _prefs.setString(sequenceKey, jsonEncode(sequence.toJson()));

  Future<Settings> loadSettings() =>
      _load(settingsKey, Settings.fromJson, () => const Settings());

  Future<void> saveSettings(Settings settings) =>
      _prefs.setString(settingsKey, jsonEncode(settings.toJson()));

  Future<T> _load<T>(
    String key,
    T Function(Object? json) decode,
    T Function() fallback,
  ) async {
    final stored = await _prefs.getString(key);
    if (stored == null) return fallback();
    try {
      return decode(jsonDecode(stored));
    } on FormatException catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'zztimer storage',
          context: ErrorDescription('while loading "$key"'),
        ),
      );
      return fallback();
    }
  }

  /// The practice the app was built for (docs/design.md § Core model).
  static TimerSequence _firstRunSequence() => TimerSequence([
    for (final name in const ['Wuji', 'Immortal post'])
      PracticeTimer.create(
        customName: name,
        duration: const Duration(minutes: 5, seconds: 10),
      ),
  ]);
}
