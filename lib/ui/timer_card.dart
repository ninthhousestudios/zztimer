import 'package:flutter/material.dart';

import '../engine/session_state.dart';
import '../model/practice_timer.dart';
import 'format.dart';
import 'now_builder.dart';

/// One timer in the list, styled after the stock clock's timer card.
class TimerCard extends StatelessWidget {
  const TimerCard({
    super.key,
    required this.index,
    required this.timer,
    required this.session,
    required this.locked,
    required this.onPlay,
    required this.onEdit,
    required this.onDelete,
  });

  /// Position in the enclosing [ReorderableListView], 0-based.
  final int index;
  final PracticeTimer timer;

  /// Set only while this timer is the session's current one: the card is
  /// highlighted and counts down.
  final ActiveSession? session;

  /// A session is active: no editing, deleting or reordering.
  final bool locked;

  /// The button in the ring. On the current card it pauses or resumes.
  final VoidCallback onPlay;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      color: session == null ? null : theme.colorScheme.secondaryContainer,
      child: InkWell(
        onTap: locked ? null : onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 24),
          child: Column(
            children: [
              Row(
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    enabled: !locked,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Icon(
                        Icons.drag_handle,
                        semanticLabel: 'Reorder',
                        color: locked ? theme.disabledColor : null,
                      ),
                    ),
                  ),
                  Text(
                    '${index + 1}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      timer.name,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Delete',
                    onPressed: locked ? null : onDelete,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              switch (session) {
                null => _Dial(
                  total: timer.duration,
                  remaining: timer.duration,
                  onPressed: onPlay,
                ),
                final Paused paused => _Dial(
                  total: paused.current.duration,
                  remaining: paused.currentRemaining,
                  tooltip: 'Resume',
                  onPressed: onPlay,
                ),
                final Running running => NowBuilder(
                  ticking: true,
                  builder: (context, now) => _Dial(
                    total: running.current.duration,
                    remaining: running.currentRemaining(now),
                    icon: Icons.pause,
                    tooltip: 'Pause',
                    onPressed: onPlay,
                  ),
                ),
              },
            ],
          ),
        ),
      ),
    );
  }
}

/// The ring with the time left and a button inside it.
class _Dial extends StatelessWidget {
  const _Dial({
    required this.total,
    required this.remaining,
    required this.onPressed,
    this.icon = Icons.play_arrow,
    this.tooltip = 'Play this timer',
  });

  final Duration total;
  final Duration remaining;
  final VoidCallback onPressed;
  final IconData icon;
  final String tooltip;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 184,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: CircularProgressIndicator(
              value: remaining.inMicroseconds / total.inMicroseconds,
              strokeWidth: 6,
              backgroundColor: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  formatRemaining(remaining),
                  style: Theme.of(context).textTheme.displayMedium?.copyWith(
                    fontWeight: .w300,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                IconButton(
                  icon: Icon(icon),
                  iconSize: 40,
                  tooltip: tooltip,
                  onPressed: onPressed,
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
