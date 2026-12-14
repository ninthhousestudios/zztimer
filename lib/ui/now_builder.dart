import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';

/// Rebuilds with the current time while [ticking] and the app is visible.
///
/// Repaint only: show time left computed from an absolute end time and `now`,
/// never by counting rebuilds. It stops while the app is hidden because the
/// session's foreground service keeps the process, and so Dart timers, alive
/// with the screen off.
class NowBuilder extends StatefulWidget {
  const NowBuilder({super.key, required this.ticking, required this.builder});

  final bool ticking;
  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<NowBuilder> createState() => _NowBuilderState();
}

class _NowBuilderState extends State<NowBuilder> {
  static const _interval = Duration(milliseconds: 200);

  late final AppLifecycleListener _lifecycle;
  Timer? _timer;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () => _setVisible(false),
      onShow: () => _setVisible(true),
    );
    _update();
  }

  @override
  void didUpdateWidget(NowBuilder old) {
    super.didUpdateWidget(old);
    _update();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _setVisible(bool visible) {
    setState(() => _visible = visible);
    _update();
  }

  void _update() {
    if (!widget.ticking || !_visible) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(_interval, (_) => setState(() {}));
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, clock.now());
}
