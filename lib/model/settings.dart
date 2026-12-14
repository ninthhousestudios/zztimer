import 'package:flutter/foundation.dart';

import '../engine/timer_spec.dart';
import 'chime.dart';
import 'practice_timer.dart';

/// App-wide settings. The constructor defaults are the first-run values.
@immutable
final class Settings {
  const Settings({this.defaultChime = Chime.bells, this.vibrate = true});

  /// Throws [FormatException] on malformed data. An unknown chime id falls
  /// back to the first-run default.
  factory Settings.fromJson(Object? json) => switch (json) {
    {'defaultChimeId': final String id, 'vibrate': final bool vibrate} =>
      Settings(
        defaultChime: Chime.byId(id) ?? const Settings().defaultChime,
        vibrate: vibrate,
      ),
    _ => throw FormatException('malformed settings', json),
  };

  final Chime defaultChime;
  final bool vibrate;

  /// The chime [timer] ends with: its override, else the default.
  Chime chimeFor(PracticeTimer timer) => timer.chimeOverride ?? defaultChime;

  Settings copyWith({Chime? defaultChime, bool? vibrate}) => Settings(
    defaultChime: defaultChime ?? this.defaultChime,
    vibrate: vibrate ?? this.vibrate,
  );

  SessionSettings toEngine() =>
      SessionSettings(vibrate: vibrate, defaultSoundId: defaultChime.id);

  Map<String, Object?> toJson() => {
    'defaultChimeId': defaultChime.id,
    'vibrate': vibrate,
  };

  @override
  bool operator ==(Object other) =>
      other is Settings &&
      other.defaultChime == defaultChime &&
      other.vibrate == vibrate;

  @override
  int get hashCode => Object.hash(defaultChime, vibrate);
}
