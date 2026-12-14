import 'package:flutter/material.dart';

import 'duration_entry.dart';

/// "00h 05m 10s" over a digit keypad, like the stock clock.
class DurationKeypad extends StatefulWidget {
  const DurationKeypad({
    super.key,
    required this.initial,
    required this.onChanged,
  });

  final DurationEntry initial;
  final ValueChanged<DurationEntry> onChanged;

  @override
  State<DurationKeypad> createState() => _DurationKeypadState();
}

class _DurationKeypadState extends State<DurationKeypad> {
  late DurationEntry _entry = widget.initial;

  /// The first digit replaces the timer's old duration instead of shifting it
  /// left; backspace edits it.
  bool _untouched = true;

  void _type(String digits) =>
      _set((_untouched ? const DurationEntry.empty() : _entry).type(digits));

  void _set(DurationEntry entry) {
    setState(() {
      _entry = entry;
      _untouched = false;
    });
    widget.onChanged(entry);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _Readout(entry: _entry),
      const SizedBox(height: 16),
      for (final row in const [
        ['1', '2', '3'],
        ['4', '5', '6'],
        ['7', '8', '9'],
      ])
        _row([for (final digit in row) _digitKey(digit)]),
      _row([
        _digitKey('00'),
        _digitKey('0'),
        _Key(
          onPressed: _entry.isZero ? null : () => _set(_entry.backspace()),
          child: const Icon(
            Icons.backspace_outlined,
            semanticLabel: 'Backspace',
          ),
        ),
      ]),
    ],
  );

  Widget _row(List<Widget> keys) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final key in keys)
        Flexible(
          child: Padding(padding: const EdgeInsets.all(6), child: key),
        ),
    ],
  );

  Widget _digitKey(String digits) =>
      _Key(onPressed: () => _type(digits), child: Text(digits));
}

class _Key extends StatelessWidget {
  const _Key({required this.onPressed, required this.child});

  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 88,
    height: 64,
    child: FilledButton.tonal(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        padding: EdgeInsets.zero,
        textStyle: Theme.of(context).textTheme.headlineSmall,
      ),
      child: child,
    ),
  );
}

class _Readout extends StatelessWidget {
  const _Readout({required this.entry});

  final DurationEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final digits = theme.textTheme.displayMedium?.copyWith(
      color: entry.isZero
          ? theme.colorScheme.onSurfaceVariant
          : theme.colorScheme.primary,
    );
    return Semantics(
      label: '${entry.hours} h ${entry.minutes} min ${entry.seconds} s',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(
          TextSpan(
            style: digits,
            children: [
              for (final (value, unit) in [
                (entry.hours, 'h '),
                (entry.minutes, 'm '),
                (entry.seconds, 's'),
              ]) ...[
                TextSpan(text: value.toString().padLeft(2, '0')),
                TextSpan(text: unit, style: theme.textTheme.titleLarge),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
