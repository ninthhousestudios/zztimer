import 'package:flutter/material.dart';

import '../engine/timer_engine.dart';
import '../model/chime.dart';

/// A tappable list of chimes. Every tap plays the chime, including a tap on
/// the one already selected.
class ChimeOptions extends StatelessWidget {
  const ChimeOptions({
    super.key,
    required this.engine,
    required this.selected,
    required this.onSelected,
  }) : defaultChime = null;

  /// Adds a "Use default" entry on top, reported as null.
  const ChimeOptions.withDefault({
    super.key,
    required this.engine,
    required this.selected,
    required this.onSelected,
    required Chime this.defaultChime,
  });

  final TimerEngine engine;
  final Chime? selected;
  final ValueChanged<Chime?> onSelected;
  final Chime? defaultChime;

  @override
  Widget build(BuildContext context) {
    final fallback = defaultChime;
    return Column(
      children: [
        if (fallback != null)
          _tile(null, 'Use default (${fallback.label})', plays: fallback),
        for (final chime in Chime.values)
          _tile(chime, chime.label, plays: chime),
      ],
    );
  }

  Widget _tile(Chime? value, String label, {required Chime plays}) => ListTile(
    leading: Icon(
      value == selected
          ? Icons.radio_button_checked
          : Icons.radio_button_unchecked,
    ),
    title: Text(label),
    selected: value == selected,
    onTap: () async {
      onSelected(value);
      await engine.previewChime(plays.id);
    },
  );
}
