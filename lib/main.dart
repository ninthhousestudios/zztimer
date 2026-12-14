import 'package:flutter/material.dart';

import 'engine/timer_engine.dart';
import 'state/app_store.dart';
import 'storage/timer_repository.dart';
import 'ui/list_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await AppStore.load(TimerRepository());
  runApp(ZzTimerApp(store: store, engine: ChannelTimerEngine()));
}

class ZzTimerApp extends StatelessWidget {
  const ZzTimerApp({super.key, required this.store, required this.engine});

  final AppStore store;
  final TimerEngine engine;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'zztimer',
    theme: appTheme,
    home: ListScreen(store: store, engine: engine),
  );
}
