import 'package:flutter/material.dart';

import '../model/practice_timer.dart';
import 'format.dart';

/// One timer in the list, styled after the stock clock's timer card.
class TimerCard extends StatelessWidget {
  const TimerCard({
    super.key,
    required this.index,
    required this.timer,
    required this.onPlay,
    required this.onEdit,
    required this.onDelete,
  });

  /// Position in the enclosing [ReorderableListView], 0-based.
  final int index;
  final PracticeTimer timer;
  final VoidCallback onPlay;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 24),
          child: Column(
            children: [
              Row(
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: Icon(Icons.drag_handle, semanticLabel: 'Reorder'),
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
                    onPressed: onDelete,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _Dial(duration: timer.duration, onPlay: onPlay),
            ],
          ),
        ),
      ),
    );
  }
}

/// The ring with the time and play button inside it.
class _Dial extends StatelessWidget {
  const _Dial({required this.duration, required this.onPlay});

  final Duration duration;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 184,
    child: Stack(
      alignment: Alignment.center,
      children: [
        const Positioned.fill(
          child: ExcludeSemantics(
            child: CircularProgressIndicator(value: 1, strokeWidth: 6),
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
                  formatRemaining(duration),
                  style: Theme.of(context).textTheme.displayMedium
                      ?.copyWith(fontWeight: .w300),
                ),
                IconButton(
                  icon: const Icon(Icons.play_arrow),
                  iconSize: 40,
                  tooltip: 'Play this timer',
                  onPressed: onPlay,
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
