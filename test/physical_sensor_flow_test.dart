import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/main.dart';
import 'package:liu_yao/reading.dart';
import 'package:sensors_plus/sensors_plus.dart' show SensorInterval;

void main() {
  testWidgets('整应用处理平台线性加速度，静止后仅录一爻，后台暂停采样', (tester) async {
    const sensorEvents = MethodChannel(
      'dev.fluttercommunity.plus/sensors/user_accel',
    );
    const sensorSettings = MethodChannel(
      'dev.fluttercommunity.plus/sensors/method',
    );
    const sensorCodec = StandardMethodCodec();
    final messenger = tester.binding.defaultBinaryMessenger;
    final subscriptions = <String>[];
    final intervals = <int>[];
    Map<String, dynamic>? session;

    messenger.setMockMethodCallHandler(sensorEvents, (call) async {
      subscriptions.add(call.method);
      return null;
    });
    messenger.setMockMethodCallHandler(sensorSettings, (call) async {
      expect(call.method, 'setUserAccelerometerSamplingPeriod');
      intervals.add(call.arguments as int);
      return null;
    });
    messenger.setMockMethodCallHandler(localStorage, (call) async {
      if (call.method == 'saveSession') {
        final raw = call.arguments as String?;
        session = raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(sensorEvents, null);
      messenger.setMockMethodCallHandler(sensorSettings, null);
      messenger.setMockMethodCallHandler(localStorage, null);
    });

    Future<void> lifecycle(AppLifecycleState state) async {
      await messenger.handlePlatformMessage(
        SystemChannels.lifecycle.name,
        SystemChannels.lifecycle.codec.encodeMessage(state.toString()),
        null,
      );
      await tester.pump();
    }

    Future<void> emit(double x, double y, double z) async {
      await messenger.handlePlatformMessage(
        sensorEvents.name,
        sensorCodec.encodeSuccessEnvelope(<double>[
          x,
          y,
          z,
          DateTime.now().microsecondsSinceEpoch.toDouble(),
        ]),
        null,
      );
      await tester.pump();
    }

    Future<void> shakeFourTimes() async {
      // The first sample crosses the threshold only in its combined magnitude.
      await emit(7, 7, 7);
      for (var i = 0; i < 3; i++) {
        // The production cooldown uses a monotonic Stopwatch. Widget-test
        // timers advance with pump(), but that real Stopwatch does not.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 185)),
        );
        await emit(26, i.isEven ? -23 : 23, 19);
      }
    }

    await lifecycle(AppLifecycleState.resumed);
    await tester.pumpWidget(const LiuYaoApp());
    await tester.pumpAndSettle();
    expect(subscriptions, ['listen']);
    expect(intervals, [SensorInterval.gameInterval.inMicroseconds]);

    await tester.enterText(
      find.byKey(const ValueKey('casting-question')),
      '这个月有消息吗？',
    );
    await tester.pump();
    await tester.tap(find.text('自己摇'));
    await tester.pumpAndSettle();
    expect(session?['lines'], isEmpty);

    for (var i = 0; i < 6; i++) {
      await emit(3, 4, i.isEven ? -4 : 4);
    }
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('装钱'), findsNothing);
    expect(find.text('摇钱'), findsNothing);
    expect(session?['pending'], isNull);

    await shakeFourTimes();
    expect(find.text('装钱'), findsWidgets);
    await tester.pump(const Duration(milliseconds: 350));
    expect(session?['pending'], isNull);
    expect(session?['lines'], isEmpty);

    await lifecycle(AppLifecycleState.paused);
    expect(subscriptions, ['listen', 'cancel']);
    for (var i = 0; i < 6; i++) {
      await emit(26, 23, 19);
    }
    await tester.pump(const Duration(milliseconds: 600));
    expect(session?['pending'], isNull);
    expect(session?['lines'], isEmpty);

    await lifecycle(AppLifecycleState.resumed);
    expect(subscriptions, ['listen', 'cancel', 'listen']);
    expect(
      intervals,
      List.filled(2, SensorInterval.gameInterval.inMicroseconds),
    );
    await shakeFourTimes();
    await tester.pump(const Duration(milliseconds: 350));
    expect(session?['pending'], isNull);

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 85)),
    );
    await emit(-26, 23, 19);
    await emit(0, 0, 0);
    await tester.pump(const Duration(milliseconds: 299));
    expect(session?['pending'], isNull);
    await tester.pump(const Duration(milliseconds: 1));
    final drawn = session?['pending'] as Map<String, dynamic>;
    expect(drawn['automatic'], isFalse);
    expect(session?['lines'], isEmpty);

    await tester.pumpAndSettle();
    expect(session?['pending'], isNull);
    expect(session?['lines'], [drawn]);
    final faces = (drawn['coins'] as List)
        .map((back) => back ? '背' : '字')
        .join();
    final initialLine = find.byKey(const ValueKey('cast-slot-1'));
    final secondLine = find.byKey(const ValueKey('cast-slot-2'));
    expect(
      find.descendant(of: initialLine, matching: find.text(faces)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: secondLine, matching: find.text('待摇')),
      findsOneWidget,
    );

    await lifecycle(AppLifecycleState.paused);
    await lifecycle(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 2));
    expect(session?['lines'], [drawn]);
    expect(subscriptions, ['listen', 'cancel', 'listen', 'cancel', 'listen']);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(subscriptions.last, 'cancel');
  });
}
