import 'dart:async';

import 'package:flutter/foundation.dart';

import '../model/settings.dart';
import '../model/timer_sequence.dart';
import '../storage/timer_repository.dart';

/// The current sequence and settings. Every change is saved straight away.
final class AppStore extends ChangeNotifier {
  AppStore._(this._repository, this._sequence, this._settings);

  static Future<AppStore> load(TimerRepository repository) async => AppStore._(
    repository,
    await repository.loadSequence(),
    await repository.loadSettings(),
  );

  final TimerRepository _repository;
  TimerSequence _sequence;
  Settings _settings;

  TimerSequence get sequence => _sequence;

  set sequence(TimerSequence value) {
    if (value == _sequence) return;
    _sequence = value;
    notifyListeners();
    unawaited(_repository.saveSequence(value));
  }

  Settings get settings => _settings;

  set settings(Settings value) {
    if (value == _settings) return;
    _settings = value;
    notifyListeners();
    unawaited(_repository.saveSettings(value));
  }
}
