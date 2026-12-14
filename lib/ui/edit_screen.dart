import 'package:flutter/material.dart';

import '../engine/timer_engine.dart';
import '../model/chime.dart';
import '../model/practice_timer.dart';
import 'chime_options.dart';
import 'duration_entry.dart';
import 'duration_keypad.dart';

/// Adds or edits one timer. Pops the saved [PracticeTimer], or nothing if the
/// user goes back.
class EditScreen extends StatefulWidget {
  const EditScreen({
    super.key,
    required this.engine,
    required this.defaultChime,
    this.timer,
  });

  final TimerEngine engine;
  final Chime defaultChime;

  /// Null adds a new timer.
  final PracticeTimer? timer;

  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends State<EditScreen> {
  late final _name = TextEditingController(text: widget.timer?.customName);
  late DurationEntry _entry = switch (widget.timer) {
    null => const DurationEntry.empty(),
    final timer => DurationEntry.fromDuration(timer.duration),
  };
  late Chime? _chime = widget.timer?.chimeOverride;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final typed = _name.text.trim();
    // Null keeps the name following the duration.
    final customName = typed.isEmpty ? null : typed;
    Navigator.of(context).pop(switch (widget.timer) {
      null => PracticeTimer.create(
        duration: _entry.duration,
        customName: customName,
        chimeOverride: _chime,
      ),
      final timer => PracticeTimer(
        id: timer.id,
        duration: _entry.duration,
        customName: customName,
        chimeOverride: _chime,
      ),
    });
  }

  Future<void> _pickChime() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => StatefulBuilder(
      builder: (_, setSheetState) => SafeArea(
        child: SingleChildScrollView(
          child: ChimeOptions.withDefault(
            engine: widget.engine,
            defaultChime: widget.defaultChime,
            selected: _chime,
            onSelected: (chime) {
              setState(() => _chime = chime);
              setSheetState(() {});
            },
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.timer == null ? 'New timer' : 'Edit timer'),
      actions: [
        TextButton(
          onPressed: _entry.isZero ? null : _save,
          child: const Text('Save'),
        ),
        const SizedBox(width: 8),
      ],
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: 'Name',
              hintText: _entry.isZero
                  ? null
                  : defaultTimerName(_entry.duration),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          DurationKeypad(
            initial: _entry,
            onChanged: (entry) => setState(() => _entry = entry),
          ),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.music_note),
            title: const Text('Sound'),
            subtitle: Text(
              _chime?.label ?? 'Use default (${widget.defaultChime.label})',
            ),
            onTap: _pickChime,
          ),
        ],
      ),
    ),
  );
}
