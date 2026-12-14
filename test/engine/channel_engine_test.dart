import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zztimer/engine/session_state.dart';
import 'package:zztimer/engine/timer_engine.dart';
import 'package:zztimer/engine/timer_spec.dart';

import 'wire_test.dart' show fixture, fixtureMap, sequence;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const methods = MethodChannel(ChannelTimerEngine.methodChannelName);
  const events = EventChannel(ChannelTimerEngine.eventChannelName);

  tearDown(() {
    messenger
      ..setMockMethodCallHandler(methods, null)
      ..setMockStreamHandler(events, null);
  });

  test('start sends the fixture payload and maps the reply', () async {
    final calls = <MethodCall>[];
    var reply = 'started';
    messenger.setMockMethodCallHandler(methods, (call) async {
      calls.add(call);
      return reply;
    });
    final engine = ChannelTimerEngine();
    const settings = SessionSettings(vibrate: true);

    expect(await engine.start(sequence, settings), isA<Started>());
    expect(calls.single.method, 'start');
    expect(calls.single.arguments, fixture('start_args.json'));

    reply = 'exactAlarmDenied';
    expect(await engine.start(sequence, settings), isA<ExactAlarmDenied>());
  });

  test('commands go over the method channel', () async {
    final methodsCalled = <String>[];
    messenger.setMockMethodCallHandler(methods, (call) async {
      methodsCalled.add(call.method);
      return call.method == 'requestNotificationPermission' ? true : null;
    });
    final engine = ChannelTimerEngine();

    await engine.pause();
    await engine.resume();
    await engine.skip();
    await engine.stop();
    expect(await engine.requestNotificationPermission(), isTrue);
    expect(methodsCalled, [
      'pause',
      'resume',
      'skip',
      'stop',
      'requestNotificationPermission',
    ]);
  });

  test('previewChime sends the sound id', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(methods, (call) async {
      calls.add(call);
      return null;
    });

    await ChannelTimerEngine().previewChime('nit_notify');
    expect(calls.single.method, 'previewChime');
    expect(calls.single.arguments, {'soundId': 'nit_notify'});
  });

  test('state events decode into SessionState', () async {
    messenger.setMockStreamHandler(
      events,
      MockStreamHandler.inline(
        onListen: (arguments, sink) {
          sink
            ..success(fixtureMap('idle_state.json'))
            ..success(fixtureMap('running_state.json'))
            ..endOfStream();
        },
      ),
    );

    final states = await ChannelTimerEngine().states.toList();
    expect(states.first, const Idle());
    expect(states.last, isA<Running>().having((s) => s.index, 'index', 1));
  });
}
