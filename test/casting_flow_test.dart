import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/casting.dart';
import 'package:liu_yao/reading.dart';
import 'package:liu_yao/tabletop.dart';
import 'package:liuyao_chart/liuyao_chart.dart';

const _movingValues = [7, 8, 6, 9, 7, 8];
const _question = '本月能否签下租约？';
const _timestamp = '2026-12-08T00:30:00+08:00';
const _longQuestion =
    '我已与出租方核对好合同地址和房间编号，并依照约定备齐所有签约材料。'
    '签之前仍需等对方审核本月提交的书面材料及双方认可的租金，'
    '本月底前能否签下这份月租 8,888.88 元的办公场地租约？';

void main() {
  testWidgets('问笺和卦桌都能打开模型设置，保留草稿且不误触换景、音效或摇卦', (tester) async {
    _smallPhone(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final storage = _SessionStorage(tester);
    final controller = CastingController(
      onPulse: (_) => fail('设置时不应响应摇动'),
      onCast: () => fail('设置时不应投掷'),
    );
    addTearDown(controller.dispose);
    await _precacheTabletop(tester);
    await tester.pumpWidget(
      MaterialApp(home: TabletopPage(controller: controller)),
    );
    await tester.pumpAndSettle();

    final field = find.byKey(const ValueKey('casting-question'));
    final model = find.byKey(const ValueKey('desk-model-settings'));
    final preset = find.byKey(const ValueKey('folio-model-preset'));
    await tester.enterText(field, _question);
    tester.view.viewInsets = const FakeViewPadding(bottom: 375);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(find.text('模型').hitTestable(), findsOneWidget);
    expect(find.byTooltip('模型设置').hitTestable(), findsOneWidget);
    await tester.tap(model);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(preset, findsOneWidget);
    await _tapVisible(tester, find.widgetWithText(TextButton, '返回'));
    expect(tester.widget<TextField>(field).controller?.text, _question);
    expect(storage.data, isNull);

    await _tapVisible(tester, find.text('自己摇'));
    final saved = storage.data;
    final target = tester.getRect(model);
    final scene = tester.getRect(find.byTooltip('换案景'));
    expect(target.width, greaterThanOrEqualTo(72));
    expect(target.height, greaterThanOrEqualTo(48));
    expect(target.left - scene.right, greaterThanOrEqualTo(8));
    await tester.tapAt(target.centerLeft + const Offset(2, 0));
    await tester.pumpAndSettle();
    expect(preset, findsOneWidget);
    controller.sample(35, 0, 0);
    expect(controller.charge, 0);
    await _tapVisible(tester, find.widgetWithText(TextButton, '返回'));
    expect(storage.muted, isFalse);
    expect(storage.data, saved);
    expect(controller.lines, isEmpty);
    expect(controller.pending, isNull);
    expect(controller.automatic, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('320 窄屏定问、逐掷、查盘、原卦重试和清空', (tester) async {
    _smallPhone(tester);

    final page = GlobalKey<TabletopPageState>();
    var toss = 0;
    var requests = 0;
    Map<String, Object?>? originalChart;
    final storage = _SessionStorage(tester);
    final controller = CastingController(
      onPulse: (intensity) => page.currentState?.pulse(intensity),
      onCast: () => page.currentState?.startCast(),
      rollCoins: (_) {
        return _coins(_movingValues[toss++]);
      },
    );
    addTearDown(controller.dispose);
    await _precacheTabletop(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: TabletopPage(
          key: page,
          controller: controller,
          readingRequest: (config, chart) async {
            expect(config.model, 'test-model');
            requests++;
            if (requests == 1) {
              originalChart = chart;
              throw const FormatException('接口鉴权失败');
            }
            expect(chart, originalChart);
            return ReadingAnswer.fromModel(
              jsonEncode({
                '占断': '事尚未定，宜俟其变。',
                '断据': [
                  {
                    '爻位': 3,
                    '依据': {'动': true},
                    '断法': '三爻发动，见所问尚有变动。',
                  },
                  {
                    '爻位': 4,
                    '依据': {'动': true},
                    '断法': '四爻也发动，可复核其变爻。',
                  },
                ],
                '应期': '待三爻所受之制解除，再看所问。',
              }),
              chart,
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final hold = find.byKey(const ValueKey('hold-to-cast'));
    final scene = find.byKey(const ValueKey('casting-scene'));
    expect(
      find.descendant(of: scene, matching: find.byType(Text)),
      findsNothing,
    );
    expect(
      find.descendant(of: scene, matching: find.byType(Icon)),
      findsNothing,
    );
    final confirm = find.text('自己摇');
    final auto = find.byKey(const ValueKey('automatic-cast'));
    expect(find.text('你想问什么？'), findsOneWidget);
    await _tapVisible(tester, confirm);
    expect(find.text('你想问什么？'), findsOneWidget);
    expect(storage.data, isNull);
    await tester.tap(find.byTooltip('先看卦桌'));
    await tester.pumpAndSettle();
    await _tapVisible(tester, auto);
    await tester.pump(const Duration(seconds: 2));
    expect(toss, 0);
    expect(controller.automatic, isFalse);
    await tester.ensureVisible(hold);
    await tester.longPress(hold);
    controller.sample(35, 0, 0);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(controller.charge, 0);
    expect(controller.lines, isEmpty);

    expect(find.text('你想问什么？'), findsOneWidget);
    await _tapVisible(tester, find.byTooltip('先看卦桌'));
    final write = find.text('写下你的问题');
    await tester.ensureVisible(write);
    await tester.tap(write);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('casting-question')),
      '  本月能否签下租约？  ',
    );
    await tester.pump();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(storage.data?['question'], _question);
    expect(storage.data?['lines'], isEmpty);

    await tester.ensureVisible(hold);
    final earlyRelease = await tester.startGesture(tester.getCenter(hold));
    await tester.pump(const Duration(milliseconds: 300));
    await earlyRelease.up();
    await tester.pumpAndSettle();
    expect(toss, 0);
    expect(controller.pending, isNull);
    expect(controller.lines, isEmpty);
    expect(storage.data?['lines'], isEmpty);

    Finder slot(int position) => find.byKey(ValueKey('cast-slot-$position'));
    for (var round = 1; round <= 6; round++) {
      expect(
        tester.getTopLeft(slot(6)).dy,
        lessThan(tester.getTopLeft(slot(1)).dy),
      );
      await tester.ensureVisible(hold);
      await tester.pump();
      final gesture = await tester.startGesture(tester.getCenter(hold));
      await tester.pump();
      expect(find.text('装钱'), findsWidgets);
      for (var tick = 0; tick < 14; tick++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(controller.charge, 5);
      expect(find.text('摇钱'), findsWidgets);
      await gesture.up();
      await tester.pump();
      expect(controller.pending?.value, _movingValues[round - 1]);
      expect(controller.lines, hasLength(round - 1));
      expect(storage.data?['lines'], hasLength(round - 1));
      expect(find.text('倒钱'), findsWidgets);
      await tester.pumpAndSettle();
      expect(controller.pending, isNull);
      expect(controller.lines, hasLength(round));
      // Check the real photo layers after the transient landing caption clears.
      await tester.pump(const Duration(milliseconds: 810));
      for (var i = 0; i < 3; i++) {
        final image = tester.widget<Image>(find.byKey(ValueKey('cash-$i')));
        final back = controller.lines.last.coins[i];
        expect(
          (image.image as AssetImage).assetName,
          back
              ? 'assets/tabletop/qianlong_reverse.png'
              : 'assets/tabletop/qianlong_obverse.png',
        );
      }
      if (round < 6) {
        expect(
          find.descendant(
            of: slot(round),
            matching: find.textContaining(RegExp('[字背]{3}')),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: slot(round + 1), matching: find.text('待摇')),
          findsOneWidget,
        );
      }
      expect(tester.takeException(), isNull);
    }

    expect(controller.lines.map((line) => line.value), _movingValues);
    expect(
      find.descendant(of: slot(3), matching: find.text('× 动')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: slot(4), matching: find.text('○ 动')),
      findsOneWidget,
    );
    expect(find.byType(ReadingPage), findsNothing);
    expect(find.textContaining('泽雷随'), findsWidgets);
    expect(find.textContaining('水火既济'), findsWidgets);
    expect(find.textContaining('三爻、四爻'), findsOneWidget);
    expect(requests, 0);

    final chart = find.byKey(const ValueKey('open-chart'));
    await _tapVisible(tester, chart);
    expect(find.byType(ReadingPage), findsOneWidget);
    expect(find.text(_question), findsOneWidget);
    expect(requests, 0);
    await _tapVisible(tester, find.widgetWithText(TextButton, '卦桌'));

    final open = find.byKey(const ValueKey('open-reading'));
    await _tapVisible(tester, open);
    expect(find.byType(ReadingPage), findsOneWidget);
    expect(find.text(_question), findsOneWidget);
    expect(requests, 1);
    expect(find.text('接口鉴权失败'), findsOneWidget);
    await _tapFolioContent(tester, find.text('原卦重试'));
    expect(find.text('事尚未定，宜俟其变。'), findsOneWidget);
    expect(requests, 2);
    expect(find.text('三爻发动，见所问尚有变动。'), findsOneWidget);
    expect(find.text('四爻也发动，可复核其变爻。'), findsNothing);
    await _tapFolioContent(
      tester,
      find.byKey(const ValueKey('reading-evidence-1')),
    );
    expect(find.text('四爻也发动，可复核其变爻。'), findsOneWidget);
    await _showFolioContent(tester, find.text('待三爻所受之制解除，再看所问。'));
    expect(controller.lines.map((line) => line.value), _movingValues);
    await _tapVisible(tester, find.widgetWithText(TextButton, '卦桌'));

    await _tapVisible(tester, open);
    expect(find.text('事尚未定，宜俟其变。'), findsOneWidget);
    expect(requests, 2);
    expect(controller.lines.map((line) => line.value), _movingValues);
    await _tapVisible(tester, find.widgetWithText(TextButton, '卦桌'));

    final restart = find.byKey(const ValueKey('restart-cast'));
    final snapshot = storage.data;
    await _tapVisible(tester, restart);
    await _tapVisible(tester, find.text('保留此卦'));
    expect(storage.data, snapshot);
    expect(controller.lines.map((line) => line.value), _movingValues);
    await _tapVisible(tester, restart);
    await _tapVisible(tester, find.text('重新起卦'));
    expect(controller.lines, isEmpty);
    expect(storage.data, isNull);
    expect(hold, findsOneWidget);
    expect(find.text('你想问什么？'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('恢复两爻，停止随缘后只保留已经掷出的轮次，再从空爻续掷', (tester) async {
    final storage = _SessionStorage(tester, values: [7, 7], muted: true);
    final page = GlobalKey<TabletopPageState>();
    var tosses = 0;
    final controller = CastingController(
      onPulse: (intensity) => page.currentState?.pulse(intensity),
      onCast: () => page.currentState?.startCast(),
      onAutomaticRound: () => page.currentState?.prepareAutomaticRound(),
      rollCoins: (_) {
        tosses++;
        return [true, true, false];
      },
    );
    addTearDown(controller.dispose);
    await _precacheTabletop(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: TabletopPage(
          key: page,
          controller: controller,
          readingRequest: (_, _) async => throw const FormatException('测试'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('你想问什么？'), findsNothing);
    expect(find.textContaining(_question), findsOneWidget);
    final recorded = controller.lines;
    expect(recorded.map((line) => line.value), [7, 7]);
    expect(tosses, 0);

    final sound = find.byTooltip('打开声音');
    expect(sound, findsOneWidget);
    expect(find.text('静音'), findsOneWidget);
    await tester.tap(sound);
    await tester.pumpAndSettle();
    expect(find.byTooltip('关闭声音'), findsOneWidget);
    expect(find.text('有声'), findsOneWidget);
    expect(storage.muted, isFalse);
    await _tapVisible(tester, find.byTooltip('换案景'));
    await _tapVisible(tester, find.text('简洁木桌'));
    await _tapVisible(tester, find.text('用这个案景'));
    expect(find.byKey(const ValueKey('actor')), findsNothing);
    await _tapVisible(tester, find.byTooltip('换案景'));
    await _tapVisible(tester, find.text('默认木桌'));
    await _tapVisible(tester, find.text('用这个案景'));
    expect(find.byKey(const ValueKey('actor')), findsOneWidget);

    final auto = find.byKey(const ValueKey('automatic-cast'));
    await tester.ensureVisible(auto);
    await tester.tap(auto);
    await tester.pump(const Duration(milliseconds: 50));
    expect(controller.automatic, isTrue);
    expect(controller.pending, isNull);
    await tester.tap(auto);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(controller.automatic, isFalse);
    expect(controller.lines, recorded);
    expect(tosses, 0);
    expect(storage.data?['lines'], hasLength(2));

    await tester.tap(auto);
    for (var i = 0; i < 60 && tosses < 2; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(controller.lines.take(2), recorded);
    expect(controller.lines, hasLength(3));
    expect(controller.pending?.automatic, isTrue);
    final drawn = controller.pending;
    expect(storage.data?['lines'], hasLength(3));

    await tester.ensureVisible(auto);
    await tester.tap(auto);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(controller.automatic, isFalse);
    expect(controller.pending, isNull);
    final settled = controller.lines;
    expect(settled, hasLength(4));
    expect(settled.last, same(drawn));
    expect(storage.data?['lines'], hasLength(4));
    expect(tosses, 2);

    await tester.ensureVisible(auto);
    await tester.tap(auto);
    for (var i = 0; i < 120 && controller.lines.length < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(controller.lines.take(4), settled);
    expect(
      controller.lines.skip(2).map((line) => line.automatic),
      everyElement(isTrue),
    );
    expect(storage.data?['lines'], hasLength(6));
    expect(tosses, 4);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.byType(ReadingPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('落定前重新启动卦桌，沿用同一枚录爻并只结算一次', (tester) async {
    _smallPhone(tester);
    final storage = _SessionStorage(tester, values: [7]);
    var draws = 0;
    await _precacheTabletop(tester);

    Future<CastingController> launch() async {
      final page = GlobalKey<TabletopPageState>();
      final controller = CastingController(
        onPulse: (intensity) => page.currentState?.pulse(intensity),
        onCast: () => page.currentState?.startCast(),
        rollCoins: (_) {
          draws++;
          return _coins(6);
        },
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: TabletopPage(key: page, controller: controller),
        ),
      );
      return controller;
    }

    final hold = find.byKey(const ValueKey('hold-to-cast'));
    final firstRun = await launch();
    await tester.pumpAndSettle();
    await tester.ensureVisible(hold);
    final gesture = await tester.startGesture(tester.getCenter(hold));
    for (var tick = 0; tick < 14; tick++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await gesture.up();
    await tester.pump();
    expect(firstRun.pending?.coins, [false, false, false]);
    expect(firstRun.lines.map((line) => line.value), [7]);
    expect(storage.data?['lines'], hasLength(1));
    expect(draws, 1);

    await tester.pumpWidget(const SizedBox.shrink());
    final restored = await launch();
    await tester.pump();
    expect(restored.lines.map((line) => line.value), [7]);
    expect(restored.pending?.coins, [false, false, false]);
    expect(restored.startedAt, _timestamp);
    expect(storage.data?['lines'], hasLength(1));

    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 3));
    expect(restored.lines.map((line) => line.value), [7, 6]);
    expect(restored.pending, isNull);
    expect(storage.data?['lines'], hasLength(2));
    expect(storage.data?['timestamp'], _timestamp);
    expect(draws, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('恢复完整卦先问新问题，点看上次的卦可继续查盘', (tester) async {
    _SessionStorage(tester, values: _movingValues);
    var requests = 0;
    final controller = CastingController(onPulse: (_) {}, onCast: () {});
    addTearDown(controller.dispose);
    await _precacheTabletop(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: TabletopPage(
          controller: controller,
          readingRequest: (_, _) async {
            requests++;
            throw const FormatException('测试');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.lines, hasLength(6));
    expect(tester.testTextInput.isVisible, isTrue);
    await _tapVisible(tester, find.text('看上次的卦'));
    expect(find.byType(ReadingPage), findsOneWidget);
    expect(find.byKey(const ValueKey('folio-chart-line-6')), findsOneWidget);
    expect(find.text('你想问什么？'), findsNothing);
    expect(requests, 0);
    await _tapVisible(tester, _readingTab);
    expect(requests, 0);
    await _tapFolioContent(tester, find.text('开始批读'));
    expect(requests, 1);
    expect(find.text('原卦重试'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('旧案缺占事时补问，批读、保存和复制沿用六爻及时刻', (tester) async {
    _smallPhone(tester);
    const longExplanation =
        '本卦三爻为老阴，这一爻发动，故将这一位置的当日条件与变爻并列阅读。'
        '所问是先前已谈妥的同一份租约，签约前仍有书面材料要由出租方确认。'
        '需复核的是三爻在原盘上的动变与后续条件，盘面信息足以定位所据的爻位。';
    final storage = _SessionStorage(
      tester,
      values: _movingValues,
      question: null,
    );
    final originalLines = storage.data!['lines'];
    final controller = CastingController(onPulse: (_) {}, onCast: () {});
    addTearDown(controller.dispose);
    final submitted = <Map<String, Object?>>[];
    final answer = Completer<ReadingAnswer>();
    await _precacheTabletop(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: TabletopPage(
          controller: controller,
          readingRequest: (_, chart) {
            submitted.add(chart);
            return answer.future;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.startedAt, _timestamp);
    expect(controller.lines.map((line) => line.value), _movingValues);
    expect(submitted, isEmpty);
    await _tapVisible(tester, find.text('看上次的卦'));
    await _tapVisible(tester, _readingTab);
    final field = find.byKey(const ValueKey('archive-question'));
    final continueReading = find.text('按原问批读');
    expect(field, findsOneWidget);
    await _tapVisible(tester, continueReading);
    expect(submitted, isEmpty);
    expect(storage.data?['lines'], originalLines);

    await tester.ensureVisible(field);
    tester.view.viewInsets = const FakeViewPadding(bottom: 270);
    addTearDown(tester.view.resetViewInsets);
    await tester.enterText(field, '  $_longQuestion  ');
    await tester.pump();
    await _showFolioContent(tester, continueReading);
    expect(continueReading.hitTestable(), findsOneWidget);
    await tester.tap(continueReading);
    tester.view.resetViewInsets();
    await tester.pump();
    expect(submitted, hasLength(1));
    expect(find.text('正在批读此卦'), findsOneWidget);
    expect(find.text('原卦重试'), findsNothing);
    final originalChart = submitted.single;
    expect(originalChart['占事'], _longQuestion);
    expect(originalChart['起卦时刻'], _timestamp);
    expect(
      (originalChart['六爻'] as List).map((row) => row['爻值']),
      _movingValues,
    );
    expect(storage.data?['question'], _longQuestion);
    expect(storage.data?['timestamp'], _timestamp);
    expect(storage.data?['lines'], originalLines);

    await tester.tap(_chartTab);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await _showFolioContent(
      tester,
      find.byKey(const ValueKey('folio-chart-line-6')),
    );
    expect(submitted, hasLength(1));
    await tester.tap(_readingTab);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('正在批读此卦'), findsOneWidget);
    expect(submitted, hasLength(1));

    answer.complete(ReadingAnswer('宜俟其变。', ['三爻 · 动\n$longExplanation']));
    await tester.pumpAndSettle();
    expect(find.text('宜俟其变。'), findsOneWidget);
    await _expectFullParagraph(tester, _longQuestion);
    await _expectFullParagraph(tester, longExplanation);
    await _tapVisible(tester, _chartTab);
    final thirdLine = find.descendant(
      of: find.byKey(const ValueKey('folio-chart-line-3')),
      matching: find.text('六三 6', findRichText: true),
    );
    await _showFolioContent(tester, thirdLine);
    expect(thirdLine, findsOneWidget);
    await _tapFolioContent(tester, find.text('复制卦案'));
    expect(jsonDecode(storage.copiedText!), originalChart);
    expect(storage.copiedText, isNot(contains('test-key')));
    expect(controller.lines.map((line) => line.value), _movingValues);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('320 窄屏卦桌点开占事可查看含金额的完整原问', (tester) async {
    _smallPhone(tester);
    final storage = _SessionStorage(
      tester,
      values: [7],
      question: _longQuestion,
    );
    final saved = storage.data;
    final controller = CastingController(onPulse: (_) {}, onCast: () {});
    addTearDown(controller.dispose);
    await _precacheTabletop(tester);
    await tester.pumpWidget(
      MaterialApp(home: TabletopPage(controller: controller)),
    );
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text(_longQuestion));
    expect(find.text('原问'), findsOneWidget);
    final fullQuestion = find.byWidgetPredicate(
      (widget) => widget is SelectableText && widget.data == _longQuestion,
    );
    expect(fullQuestion, findsOneWidget);
    expect(tester.widget<SelectableText>(fullQuestion).maxLines, isNull);
    await _tapVisible(tester, find.text('返回卦桌'));
    expect(fullQuestion, findsNothing);
    expect(controller.lines.map((line) => line.value), [7]);
    expect(storage.data, saved);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('经文分列本卦动爻与之卦，设置校验接口并返回经文页签', (tester) async {
    _smallPhone(tester);
    final storage = _SessionStorage(tester);
    final chart = buildChart(
      _movingValues,
      question: _question,
      timestamp: _timestamp,
    );
    var requests = 0;
    await _mockClassicsAsset(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingPage(
          chart: chart,
          initialTab: 0,
          autoRead: false,
          request: (_, _) async {
            requests++;
            throw const FormatException('测试');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    Finder chartLine(int position) =>
        find.byKey(ValueKey('folio-chart-line-$position'));
    expect(
      tester.getTopLeft(chartLine(6)).dy,
      lessThan(tester.getTopLeft(chartLine(1)).dy),
    );
    final lineDetail = find.byKey(const ValueKey('folio-chart-detail-3'));
    await _showFolioContent(tester, lineDetail);
    final originalFact = find.descendant(
      of: lineDetail,
      matching: find.textContaining('老阴发动'),
    );
    expect(originalFact, findsNothing);
    await _tapFolioContent(tester, lineDetail);
    expect(originalFact, findsOneWidget);

    await _tapVisible(tester, _classicsTab);
    const baseJudgment = '随：元亨。利贞。无咎。';
    const changedJudgment = '既济：亨小。利贞。初吉终乱。';
    const thirdLine = '六三：系丈夫，失小子。随，有求得利，居贞。';
    const fourthLine = '九四：随有获，贞凶。有孚在道，以明，何咎。';
    const baseFirstLine = '初九：官有渝，贞吉。出门交有功。';
    const changedFirstLine = '初九：曳其轮，濡其尾，无咎。';
    expect(find.text(baseJudgment), findsOneWidget);
    expect(find.text(thirdLine), findsOneWidget);
    expect(find.text(fourthLine), findsOneWidget);
    expect(find.text(baseFirstLine), findsNothing);
    expect(find.text(changedFirstLine), findsNothing);
    await _showFolioContent(tester, find.text(changedJudgment));
    expect(find.text(changedJudgment), findsOneWidget);
    final baseLines = find.byKey(const ValueKey('classic-lines-base'));
    await _tapFolioContent(tester, baseLines, delta: -100);
    expect(find.text(baseFirstLine), findsOneWidget);
    final changedLines = find.byKey(const ValueKey('classic-lines-changed'));
    await _tapFolioContent(tester, changedLines);
    expect(find.text(changedFirstLine), findsOneWidget);
    await _tapFolioContent(
      tester,
      find.byKey(const ValueKey('classic-source-changed')),
    );
    expect(
      storage.openedSource,
      'https://zh.wikisource.org/zh-hans/%E5%91%A8%E6%98%93/%E6%97%A2%E6%BF%9F',
    );

    await _tapVisible(tester, find.byTooltip('模型设置'));
    final endpoint = find.byKey(const ValueKey('folio-endpoint'));
    final model = find.byKey(const ValueKey('folio-model-id'));
    final key = find.byKey(const ValueKey('folio-api-key'));
    final save = find.text('保存');
    await _showFolioContent(tester, endpoint);
    await tester.enterText(endpoint, 'http://example.invalid/v1/responses');
    await _showFolioContent(tester, model, delta: -100);
    await tester.enterText(model, 'replacement-model');
    await _showFolioContent(tester, key);
    expect(tester.widget<TextField>(key).obscureText, isTrue);
    await tester.enterText(key, 'replacement-key');
    await tester.pump();
    await _tapFolioContent(tester, save);
    await _showFolioContent(tester, endpoint, delta: -100);
    expect(endpoint, findsOneWidget);
    expect(storage.config.model, 'test-model');
    await tester.enterText(endpoint, 'https://example.invalid/v1/responses');
    await tester.pump();
    await _showFolioContent(tester, key);
    await tester.enterText(key, 'replacement-key');
    await tester.pump();
    await _tapFolioContent(tester, save);
    expect(endpoint, findsNothing);
    expect(storage.config.model, 'replacement-model');
    expect(
      storage.config.endpoint.toString(),
      'https://example.invalid/v1/responses',
    );
    expect(storage.config.key, 'replacement-key');
    await _showFolioContent(tester, changedLines);
    expect(changedLines, findsOneWidget);
    expect(requests, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('例题可套用或修改，暂退保留草稿，第一掷后锁定原问', (tester) async {
    _smallPhone(tester);
    final storage = _SessionStorage(tester);
    final page = GlobalKey<TabletopPageState>();
    final controller = CastingController(
      onPulse: (v) => page.currentState?.pulse(v),
      onCast: () => page.currentState?.startCast(),
    );
    addTearDown(controller.dispose);
    await _precacheTabletop(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: TabletopPage(key: page, controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('casting-question'));
    await _tapVisible(tester, find.byKey(const ValueKey('question-拿证件')));
    expect(tester.widget<TextField>(field).controller!.text, contains('证件'));
    await tester.enterText(field, _question);
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.byTooltip('先看卦桌'));
    expect(storage.data, isNull);
    await _tapVisible(tester, find.text('填写问题'));
    expect(tester.widget<TextField>(field).controller!.text, _question);
    await _tapVisible(tester, find.text('自己摇'));
    await _tapVisible(tester, find.text(_question));
    expect(find.text('修改问题'), findsOneWidget);
    controller.sample(40, 0, 0);
    expect(controller.charge, 0);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(tester.view.resetViewInsets);
    const edited = '我本月能收到尾款吗？';
    await tester.enterText(field, edited);
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('保存修改'));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(storage.data?['question'], edited);
    final hold = find.byKey(const ValueKey('hold-to-cast'));
    await tester.tap(hold);
    await tester.pumpAndSettle();
    expect(find.textContaining('还没摇好'), findsOneWidget);
    final gesture = await tester.startGesture(tester.getCenter(hold));
    await tester.pump(const Duration(milliseconds: 360));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('松手落钱'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.lines, hasLength(1));
    await _tapVisible(tester, find.text(edited));
    expect(find.text('原问'), findsOneWidget);
    expect(field, findsNothing);
    controller.sample(35, 0, 0);
    expect(controller.charge, 0);
    expect(storage.data?['question'], edited);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('无模型也能读伏神和日月，静爻可直接展开，切换后保留', (tester) async {
    _smallPhone(tester);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(localStorage, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(localStorage, null));
    final chart = buildChart(
      [7, 8, 7, 8, 8, 7],
      question: '所候公文何日能领到？',
      historicalMonth: '卯',
      historicalDay: '壬辰',
    );
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingPage(
          chart: chart,
          request: (_, _) async {
            calls++;
            throw const FormatException();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('问文书 · 先看父母爻'), findsOneWidget);
    expect(find.textContaining('二爻下伏父母'), findsOneWidget);
    await _tapFolioContent(tester, find.byKey(const ValueKey('guide-terms')));
    await _showFolioContent(tester, find.textContaining('用神是代表'));
    await _tapVisible(tester, _chartTab);
    final first = find.byKey(const ValueKey('folio-chart-line-1'));
    await _tapFolioContent(tester, first);
    expect(find.textContaining('安静，'), findsOneWidget);
    await _tapVisible(tester, _readingTab);
    await _tapVisible(tester, _chartTab);
    await _showFolioContent(tester, find.textContaining('安静，'));
    expect(calls, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('手动联网开关可保留，主动解读后可复制纯文本', (tester) async {
    _smallPhone(tester);
    final storage = _SessionStorage(tester);
    storage.config = ReadingConfig(
      ReadingConfig.deepSeekEndpoint,
      ReadingConfig.deepSeekModel,
      'test-key',
      automatic: false,
    );
    var requests = 0;
    final chart = buildChart(
      _movingValues,
      question: _question,
      timestamp: _timestamp,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingPage(
          chart: chart,
          request: (_, _) async {
            requests++;
            return ReadingAnswer('租约仍需双方确认。', ['三爻 · 月日\n示例断据']);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(requests, 0);
    await _tapVisible(tester, find.byTooltip('模型设置'));
    expect(find.byKey(const ValueKey('folio-endpoint')), findsNothing);
    final toggle = find.byKey(const ValueKey('automatic-reading'));
    await _showFolioContent(tester, toggle);
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    await _tapFolioContent(tester, find.text('保存'));
    expect(storage.config.automatic, isFalse);
    await _tapVisible(tester, _chartTab);
    await _tapVisible(tester, _readingTab);
    expect(requests, 0);
    await _tapFolioContent(tester, find.text('开始批读'));
    expect(requests, 1);
    await _tapFolioContent(tester, find.text('复制解卦'));
    expect(storage.copiedText, contains(_question));
    expect(storage.copiedText, contains('租约仍需双方确认。'));
    expect(storage.copiedText, contains('示例断据'));
    expect(storage.copiedText, isNot(contains('test-key')));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('进程重开后从当前卦案恢复已核批读，切换页面不重发', (tester) async {
    _smallPhone(tester);
    const question = '这件事能顺利吗？';
    final storage = _SessionStorage(
      tester,
      values: _movingValues,
      question: question,
    );
    final chart = buildChart(
      _movingValues,
      question: question,
      timestamp: _timestamp,
    );
    final row = (chart['六爻'] as List)[2] as Map;
    const verdict = '仍有变动，暂难定论。';
    storage._encoded = jsonEncode({
      ...storage.data!,
      'reading': {
        'cast': jsonEncode([
          question,
          _timestamp,
          chart['月建'],
          chart['日辰'],
          ..._movingValues,
        ]),
        'repair': false,
        'source': jsonEncode({
          '占辞': verdict,
          '断据': [
            {
              '爻位': 3,
              '依据': {'干支': row['干支'], '动': true},
              '断法': '动变',
              '角色': '用神',
              '作用': '待变',
            },
          ],
          '应期': null,
        }),
      },
    });
    final controller = CastingController(onCast: () {}, onPulse: (_) {});
    addTearDown(controller.dispose);
    await _precacheTabletop(tester);
    await _mockClassicsAsset(tester);
    var requests = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: TabletopPage(
          controller: controller,
          readingRequest: (_, _) async {
            requests++;
            throw const FormatException();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('看上次的卦'));
    await _tapVisible(tester, _readingTab);
    expect(find.text(verdict), findsOneWidget);
    expect(find.textContaining('本爻化'), findsOneWidget);
    expect(requests, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('大字号小屏保留操作区，静卦不重复显示之卦', (tester) async {
    _smallPhone(tester);
    tester.view.physicalSize = const Size(320, 510);
    tester.platformDispatcher.textScaleFactorTestValue = 1.45;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    _SessionStorage(tester, values: [7, 7, 7, 7, 7, 7]);
    final controller = CastingController(onPulse: (_) {}, onCast: () {});
    addTearDown(controller.dispose);
    await _precacheTabletop(tester);
    await tester.pumpWidget(
      MaterialApp(home: TabletopPage(controller: controller)),
    );
    await tester.pumpAndSettle();
    await _tapVisible(tester, find.text('看上次的卦'));
    await _tapVisible(tester, find.widgetWithText(TextButton, '卦桌'));
    expect(find.text('查看解卦').hitTestable(), findsOneWidget);
    expect(find.text('乾为天'), findsOneWidget);
    expect(find.text('静卦'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('静卦经文可查全卦六爻，且没有之卦的爻辞', (tester) async {
    final chart = buildChart(
      [7, 7, 7, 7, 7, 7],
      question: _question,
      timestamp: _timestamp,
    );
    await _mockClassicsAsset(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingPage(
          chart: chart,
          initialTab: 2,
          autoRead: false,
          request: (_, _) => throw StateError('经文页不应请求模型'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('乾：元亨。利贞。'), findsOneWidget);
    expect(find.text('初九：潜龙勿用。'), findsNothing);
    expect(find.byKey(const ValueKey('classic-lines-changed')), findsNothing);
    await _tapFolioContent(
      tester,
      find.byKey(const ValueKey('classic-lines-base')),
    );
    expect(find.text('初九：潜龙勿用。'), findsOneWidget);
    expect(find.text('上九：亢龙，有悔。'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

void _smallPhone(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 640);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

List<bool> _coins(int value) => List.generate(3, (coin) => coin < value - 6);

Future<void> _tapVisible(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

final _chartTab = find.byKey(const ValueKey('folio-tab-0'));
final _readingTab = find.byKey(const ValueKey('folio-tab-1'));
final _classicsTab = find.byKey(const ValueKey('folio-tab-2'));

Future<void> _showFolioContent(
  WidgetTester tester,
  Finder target, {
  double delta = 100,
}) async {
  if (target.evaluate().isEmpty) {
    final vertical = find.descendant(
      of: find.byType(ListView),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.scrollUntilVisible(target, delta, scrollable: vertical);
  }
  await tester.ensureVisible(target);
  await tester.pump();
}

Future<void> _tapFolioContent(
  WidgetTester tester,
  Finder target, {
  double delta = 100,
}) async {
  await _showFolioContent(tester, target, delta: delta);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _expectFullParagraph(WidgetTester tester, String text) async {
  final target = find.text(text);
  await _showFolioContent(tester, target);
  final paragraph = tester.renderObject<RenderParagraph>(target);
  expect(paragraph.didExceedMaxLines, isFalse);
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: text.length),
  );
  expect(boxes.length, greaterThan(1));
  for (final box in boxes) {
    expect(box.left, greaterThanOrEqualTo(0));
    expect(box.right, lessThanOrEqualTo(paragraph.size.width + 1));
    expect(box.bottom, lessThanOrEqualTo(paragraph.size.height + 1));
  }
}

Future<void> _mockClassicsAsset(WidgetTester tester) async {
  const asset = '.agents/skills/liuyao-jiegua/references/周易经文.json';
  final bytes = await tester.runAsync(() => rootBundle.load(asset));
  expect(bytes, isNotNull);
  final messenger = tester.binding.defaultBinaryMessenger;
  rootBundle.evict(asset);
  final encodedKey = Uri(path: Uri.encodeFull(asset)).path;
  messenger.setMockMessageHandler('flutter/assets', (message) async {
    return const StringCodec().decodeMessage(message) == encodedKey
        ? bytes
        : null;
  });
  addTearDown(() {
    messenger.setMockMessageHandler('flutter/assets', null);
    rootBundle.evict(asset);
  });
}

Future<void> _precacheTabletop(WidgetTester tester) async {
  await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
  await tester.runAsync(() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final context = tester.element(find.byType(ScaffoldMessenger));
    final artwork = manifest.listAssets().where(
      (asset) => asset.startsWith('assets/tabletop/'),
    );
    await Future.wait(artwork.map((asset) => preloadTabletop(asset, context)));
  });
}

class _SessionStorage {
  _SessionStorage(
    WidgetTester tester, {
    List<int> values = const [],
    String? question = _question,
    this.muted = false,
  }) {
    if (values.isNotEmpty) {
      _encoded = jsonEncode({
        'question': ?question,
        'timestamp': _timestamp,
        'lines': [
          for (final value in values)
            {'coins': _coins(value), 'automatic': false},
        ],
      });
    }
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(localStorage, (call) async {
      switch (call.method) {
        case 'loadConfig':
          return config.encode();
        case 'saveConfig':
          config = ReadingConfig.decode(call.arguments as String);
        case 'loadSession':
          return _encoded;
        case 'saveSession':
          _encoded = call.arguments as String?;
        case 'loadMuted':
          return muted;
        case 'saveMuted':
          muted = call.arguments as bool;
        case 'openClassicSource':
          openedSource = call.arguments as String;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(localStorage, null));
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedText = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
  }

  String? _encoded;
  bool muted;
  ReadingConfig config = ReadingConfig(
    'https://example.invalid/v1/chat/completions',
    'test-model',
    'test-key',
    automatic: true,
  );
  String? copiedText;
  String? openedSource;

  Map<String, dynamic>? get data =>
      _encoded == null ? null : jsonDecode(_encoded!) as Map<String, dynamic>;
}
