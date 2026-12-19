import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/casting.dart';
import 'package:liu_yao/reading.dart' show localStorage, ManualCastPage;
import 'package:liu_yao/tabletop.dart';
import 'package:liu_yao/sanqing_bell.dart';

Future<CastingController> _desk(
  WidgetTester tester, {
  bool fresh = false,
  String question = '我本月能收到等候的文书吗？',
  String? timestamp = '2026-12-08T10:00:00+08:00',
  int count = 1,
  List<String?>? writes,
  Future<Object?> Function(MethodCall call)? settings,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 640);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(localStorage, (call) async {
    if (call.method == 'saveSession') writes?.add(call.arguments as String?);
    if (settings != null && call.method.contains('Desk')) return settings(call);
    if (fresh || call.method != 'loadSession') return null;
    return jsonEncode({
      'question': question,
      'timestamp': timestamp,
      'lines': [
        for (int i = 0; i < count; i++)
          {
            'coins': [false, false, false],
          },
      ],
    });
  });
  addTearDown(() => messenger.setMockMethodCallHandler(localStorage, null));

  await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
  await tester.runAsync(() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final context = tester.element(find.byType(ScaffoldMessenger));
    if (settings != null) {
      await precacheImage(FileImage(File('assets/tabletop/wood.jpg')), context);
    }
    for (final asset in manifest.listAssets().where(
      (a) => a.startsWith('assets/tabletop/'),
    )) {
      await preloadTabletop(asset, context);
    }
  });
  final page = GlobalKey<TabletopPageState>();
  final controller = CastingController(
    onPulse: (value) => page.currentState?.pulse(value),
    onCast: () => page.currentState?.startCast(),
    rollCoins: (_) => [true, true, true],
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: TabletopPage(key: page, controller: controller),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  final field = find.byKey(const ValueKey('casting-question'));
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('首次打开直接显示输入法，例子可清空，完成键不自动掷钱', (t) async {
    final c = await _desk(t, fresh: true);
    expect(t.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    expect(t.testTextInput.isVisible, isTrue);
    await tap(t, find.text('收钱'));
    expect(t.widget<TextField>(field).controller!.text, '我这周能收到这笔钱吗？');
    await tap(t, find.byTooltip('清空问题'));
    expect(t.widget<TextField>(field).controller!.text, isEmpty);
    await t.enterText(field, '我这周能找到工作吗？');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(field, findsNothing);
    expect(c.lines, isEmpty);
    expect(c.automatic, isFalse);
    expect(t.testTextInput.isVisible, isFalse);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('问笺实时提示，纯符号不能提交，简短明确的问题可直接定问', (t) async {
    final writes = <String?>[];
    final controller = await _desk(t, fresh: true, writes: writes);
    await t.enterText(field, '  ？？！');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(field, findsOneWidget);
    expect(find.textContaining('请用文字'), findsOneWidget);
    expect(writes, isEmpty);

    await t.enterText(field, '能成吗？');
    await t.pumpAndSettle();
    expect(find.textContaining('期待的结果'), findsOneWidget);
    expect(
      t.widget<TextButton>(find.widgetWithText(TextButton, '自己摇')).onPressed,
      isNotNull,
    );
    const question = '本月能挣到两千吗？';
    await t.enterText(field, question);
    await t.pumpAndSettle();
    expect(find.textContaining('期待的结果'), findsNothing);
    await tap(t, find.text('自己摇'));
    expect(jsonDecode(writes.last!)['question'], question);
    expect(controller.lines, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('新问题先保留旧卦，取消不换卦，确认自动摇后才重新开始', (t) async {
    final writes = <String?>[];
    final c = await _desk(t, count: 6, writes: writes);
    final old = c.startedAt;
    expect(t.testTextInput.isVisible, isTrue);
    await tap(t, find.text('找工作'));
    await tap(t, find.text('自动摇 6 次'));
    await tap(t, find.text('保留此卦'));
    expect(c.lines, hasLength(6));
    expect(c.startedAt, old);
    expect(writes, isEmpty);
    expect(t.widget<TextField>(field).controller!.text, contains('工作'));
    await tap(t, find.text('自动摇 6 次'));
    await t.ensureVisible(find.text('重新起卦'));
    await t.tap(find.text('重新起卦'));
    await t.pump(const Duration(milliseconds: 40));
    expect(c.automatic, isTrue);
    expect(c.lines, isEmpty);
    expect(jsonDecode(writes.last!)['question'], contains('找到工作'));
    c.stopAutomatically();
    await t.pumpAndSettle();
    expect(c.pending, isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('提问时可点三清铃，选照片取消不会改动背景或草稿', (t) async {
    final calls = <String>[];
    final c = await _desk(
      t,
      fresh: true,
      settings: (call) async {
        calls.add(call.method);
        return null;
      },
    );
    await t.enterText(field, '明天有回音吗？');
    await tap(t, find.byTooltip('关闭声音'));
    expect(t.widget<SanqingBell>(find.byType(SanqingBell)).muted, isTrue);
    await tap(t, find.byTooltip('换案景'));
    await tap(t, find.text('我的照片'));
    expect(calls, contains('pickDeskImage'));
    await tap(t, find.byTooltip('取消换景'));
    expect(calls, isNot(contains('saveDeskStyle')));
    expect(t.widget<TextField>(field).controller!.text, '明天有回音吗？');
    expect(c.lines, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('照片仅在确认后生效，调整可保存，移除不会改动摇卦记录', (t) async {
    const file = 'assets/tabletop/wood.jpg';
    final calls = <MethodCall>[];
    final writes = <String?>[];
    final c = await _desk(
      t,
      writes: writes,
      settings: (call) async {
        calls.add(call);
        return switch (call.method) {
          'pickDeskImage' || 'saveDeskImage' => file,
          _ => null,
        };
      },
    );
    await tap(t, find.byTooltip('换案景'));
    await tap(t, find.text('我的照片'));
    expect(find.byKey(const ValueKey('desk-photo')), findsOneWidget);
    await tap(t, find.byTooltip('放大'));
    await t.drag(
      find.byKey(const ValueKey('desk-preview')),
      const Offset(55, 0),
    );
    await t.pumpAndSettle();
    expect(calls.any((e) => e.method == 'saveDeskImage'), isFalse);
    await tap(t, find.text('用这个案景'));
    final saved = calls
        .singleWhere((e) => e.method == 'saveDeskImage')
        .arguments;
    expect(saved['path'], file);
    expect(jsonDecode(saved['style'])['zoom'], 1.25);
    expect(jsonDecode(saved['style'])['x'], lessThan(0));
    expect(find.byKey(const ValueKey('desk-photo')), findsOneWidget);
    await tap(t, find.byTooltip('换案景'));
    await tap(t, find.text('移除案景照片'));
    expect(calls.any((e) => e.method == 'resetDeskImage'), isFalse);
    await tap(t, find.text('确认移除并保存'));
    expect(calls.any((e) => e.method == 'resetDeskImage'), isTrue);
    expect(find.byKey(const ValueKey('desk-photo')), findsNothing);
    expect(c.lines.length, 1);
    expect(writes, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('旧案时间错误时先保留原爻，取消或输入无效时间不会覆盖，也不会起新卦', (tester) async {
    final writes = <String?>[];
    final controller = await _desk(
      tester,
      timestamp: '2026-02-30T10:00:00+08:00',
      writes: writes,
    );
    expect(find.text('请核对起卦时间'), findsOneWidget);
    expect(find.text('你想问什么？'), findsNothing);
    await tester.tap(find.text('暂不修改'));
    await tester.pumpAndSettle();
    controller.sample(35, 0, 0);
    expect(controller.charge, 0);
    await tester.tap(find.byKey(const ValueKey('repair-cast-time')));
    await tester.pumpAndSettle();
    final input = find.byKey(const ValueKey('cast-time-input'));
    final confirm = find.byKey(const ValueKey('confirm-cast-time'));
    await tester.enterText(input, '2026-02-28 10:00:00');
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(input, findsOneWidget);
    expect(writes, isEmpty);
    await tester.enterText(input, '2026-02-28 10:00:00+05:45');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(writes, isEmpty);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(input, findsNothing);
    expect(controller.startedAt, '2026-02-28T10:00:00+05:45');
    expect(controller.lines.single.value, 6);
    final saved = jsonDecode(writes.single!);
    expect(saved['timestamp'], controller.startedAt);
    expect(saved['lines'][0]['coins'], [false, false, false]);
    controller.sample(35, 0, 0);
    expect(controller.charge, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('完整六爻缺少时间不排盘，修正后显示原盘', (tester) async {
    final controller = await _desk(tester, timestamp: null, count: 6);
    expect(controller.lines, hasLength(6));
    expect(find.byKey(const ValueKey('folio-tab-0')), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('cast-time-input')),
      '2026-12-08 10:00+08:00',
    );
    await tester.tap(find.byKey(const ValueKey('confirm-cast-time')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('folio-tab-0')), findsOneWidget);
    expect(controller.lines, hasLength(6));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('完成最后一爻才发现时钟越界，也应提示修正并保留六爻', (tester) async {
    final controller = await _desk(tester, count: 5);
    controller.startedAt = '2101-01-01T00:01:00+14:00';
    controller.finishAutomatically();
    await tester.pump(CastingController.automaticLeadTime);
    await tester.pumpAndSettle();
    expect(controller.lines, hasLength(6));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('请核对起卦时间'), findsOneWidget);
    expect(find.textContaining('1900'), findsOneWidget);
    expect(find.byKey(const ValueKey('folio-tab-0')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('问笺可直接进入导入页，返回保留草稿', (tester) async {
    await _desk(tester, fresh: true);
    final input = find.byKey(const ValueKey('casting-question'));
    await tester.enterText(input, '这周能收到回信吗？');
    await tester.pumpAndSettle();
    final link = find.byKey(const ValueKey('import-cast'));
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('manual-json')), findsOneWidget);
    Navigator.of(tester.element(find.byType(ManualCastPage))).pop();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(input).controller?.text, '这周能收到回信吗？');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('给旧案补写问题时不显示新卦的手录入口', (tester) async {
    final controller = await _desk(tester, question: '');
    expect(find.byKey(const ValueKey('casting-question')), findsOneWidget);
    expect(find.byKey(const ValueKey('manual-cast')), findsNothing);
    expect(controller.lines.single.value, 6);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('进入手工录卦传递问题，返回保留问笺，期间不触发投掷', (tester) async {
    final controller = await _desk(tester, fresh: true);
    final input = find.byKey(const ValueKey('casting-question'));
    const draft = '这周能收到回信吗？';
    await tester.enterText(input, draft);
    await tester.pumpAndSettle();
    final manual = find.byKey(const ValueKey('manual-cast'));
    await tester.ensureVisible(manual);
    await tester.tap(manual);
    await tester.pumpAndSettle();
    final route = find.byType(ManualCastPage);
    expect(tester.widget<ManualCastPage>(route).initialQuestion, draft);
    controller.sample(35, 0, 0);
    expect(controller.charge, 0);
    Navigator.of(tester.element(route)).pop();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(input).controller?.text, draft);
    expect(controller.lines, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('恢复后查看爻位可复核三钱和阴阳变化，查阅时暂停摇动', (tester) async {
    final controller = await _desk(tester);
    final slot = find.byKey(const ValueKey('cast-slot-1'));
    await tester.ensureVisible(slot);
    await tester.tap(slot);
    await tester.pumpAndSettle();
    expect(find.text('2 + 2 + 2 = 6'), findsOneWidget);
    expect(find.textContaining('之卦变为阳爻'), findsOneWidget);
    controller.sample(35, 0, 0);
    expect(controller.charge, 0);
    await tester.tap(find.text('返回卦桌'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('coin-rules')));
    await tester.pumpAndSettle();
    expect(find.text('三钱怎么计分'), findsOneWidget);
    await tester.tap(find.text('返回卦桌'));
    await tester.pumpAndSettle();
    expect(controller.lines.single.value, 6);
    controller.sample(35, 0, 0);
    expect(controller.charge, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('轻点、滑动不误掷，直接长按龟壳松手只落一爻', (tester) async {
    final controller = await _desk(tester);
    final scene = find.byKey(const ValueKey('casting-scene'));
    await tester.ensureVisible(scene);
    await tester.tap(scene);
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.charge, 0);
    expect(controller.holding, isFalse);
    await tester.drag(scene, const Offset(0, 35));
    await tester.pumpAndSettle();
    expect(controller.holding, isFalse);
    expect(controller.charge, 0);
    // A slow drag that crosses the scroll threshold must not become a cast
    // even if the finger rests on the scene for long enough afterwards.
    final scroll = await tester.startGesture(tester.getCenter(scene));
    await tester.pump(const Duration(milliseconds: 135));
    await scroll.moveBy(const Offset(0, 20));
    await tester.pump(const Duration(seconds: 2));
    await scroll.up();
    await tester.pumpAndSettle();
    expect(controller.lines, hasLength(1));
    expect(controller.charge, 0);
    final gesture = await tester.startGesture(tester.getCenter(scene));
    for (var tick = 0; tick < 16; tick++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(controller.holding, isTrue);
    expect(controller.charge, CastingController.maxCharge);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.lines.map((line) => line.value), [6, 9]);
    expect(
      find.descendant(of: scene, matching: find.byType(Text)),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('320 窄屏、大字及键盘下可定问，已录问题原样保存', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final controller = await _desk(tester, fresh: true);
    expect(find.byKey(const ValueKey('manual-cast')), findsOneWidget);
    final input = find.byKey(const ValueKey('casting-question'));
    await tester.enterText(input, '这周能收到回信吗？');
    tester.view.viewInsets = const FakeViewPadding(bottom: 265);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final confirm = find.text('自己摇').hitTestable();
    expect(confirm, findsOneWidget);
    await tester.tap(confirm);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.text('这周能收到回信吗？'), findsWidgets);
    expect(controller.lines, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
