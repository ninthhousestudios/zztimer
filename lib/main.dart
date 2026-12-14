import 'package:flutter/material.dart';

import 'engine/timer_engine.dart';
import 'state/app_store.dart';
import 'state/session_notifier.dart';
import 'storage/timer_repository.dart';
import 'ui/list_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await AppStore.load(TimerRepository());
  final engine = ChannelTimerEngine();
  runApp(
    ZzTimerApp(store: store, engine: engine, session: SessionNotifier(engine)),
  );
}

class ZzTimerApp extends StatelessWidget {
  const ZzTimerApp({
    super.key,
    required this.store,
    required this.engine,
    required this.session,
  });

  final AppStore store;
  final TimerEngine engine;
  final SessionNotifier session;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'zztimer',
    theme: appTheme,
    home: ListScreen(store: store, engine: engine, session: session),
  );
}
