import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/reading.dart';
import 'package:liuyao_chart/liuyao_chart.dart';

Finder _by(String name) => find.byKey(ValueKey(name));

void _configure(WidgetTester tester) {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    localStorage,
    (call) async => call.method == 'loadConfig'
        ? ReadingConfig(
            'https://example.invalid/v1/messages',
            'sample-model',
            'test-only-key',
            automatic: true,
          ).encode()
        : null,
  );
  addTearDown(() => messenger.setMockMethodCallHandler(localStorage, null));
}

Future<void> _visit(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      target,
      120,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  const values = [7, 8, 7, 8, 8, 7];
  const question = '所候公文何日能领到？';
  Map<String, Object?> paper() => buildChart(
    values,
    question: question,
    historicalMonth: '卯',
    historicalDay: '壬辰',
  );

  testWidgets('小屏大字下白话简析可点回主据和参照，无须重新发送', (tester) async {
    _configure(tester);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 560);
    tester.platformDispatcher.textScaleFactorTestValue = 1.45;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final chart = paper();
    final session = ReadingSession();
    addTearDown(session.dispose);
    const sign = '有没有收到明确的领取通知。';
    final source = jsonEncode({
      '占辞': '公文有望领到，但眼下还需要等。',
      '简析': {'主据': 1, '参照': 2, '理由': '文书能得到支持，但暂时还没有交到手里的迹象。', '观察': sign},
      '断据': [
        for (final p in [2, 4])
          {
            '爻位': p,
            '依据': {'干支': (chart['六爻'] as List)[p - 1]['干支'], '动': false},
            '角色': p == 2 ? '用神' : '主因',
            '断法': p == 2 ? '飞伏' : '月日',
            '作用': '待变',
          },
      ],
      '应期': '二爻·伏神值日',
    });
    await tester.runAsync(
      () => session.restoreReading({
        'cast': jsonEncode([question, null, '卯', '壬辰', ...values]),
        'source': source,
        'repair': false,
      }, chart),
    );
    expect(session.savedReading?['source'], source);
    int calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingPage(
          chart: chart,
          session: session,
          request: (_, _) async {
            calls++;
            throw StateError('unexpected network');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_by('reading-mode'), findsOneWidget);
    expect(_by('effect-link-0'), findsNothing);
    await _visit(tester, find.text('专业详解'));
    expect(_by('effect-link-0'), findsOneWidget);
    await _visit(tester, _by('effect-link-0'));
    expect(_by('folio-chart-expanded-2'), findsOneWidget);
    await _visit(tester, _by('folio-tab-1'));
    await tester.scrollUntilVisible(
      find.text('简明解卦'),
      -120,
      scrollable: find.byType(Scrollable).first,
    );
    await _visit(tester, find.text('简明解卦'));
    expect(_by('effect-link-0'), findsNothing);
    for (final (index, position) in [(1, 2), (2, 4)]) {
      await _visit(tester, _by('brief-link-$index'));
      expect(_by('folio-chart-expanded-$position'), findsOneWidget);
      expect(_by('folio-chart-line-$position').hitTestable(), findsOneWidget);
      await _visit(tester, _by('folio-tab-1'));
    }
    await tester.scrollUntilVisible(
      find.text(sign),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(calls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('已配置自动解读也不能把改写的盘面交给模型', (tester) async {
    _configure(tester);
    int calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingPage(
          chart: {...paper(), '本卦': '伪'},
          request: (_, _) async {
            calls++;
            throw StateError('unexpected network');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('这份记录需要核对'), findsOneWidget);
    expect(calls, 0);
    expect(tester.takeException(), isNull);
  });

  for (final near in [true, false]) {
    testWidgets(near ? '立春前后两分钟暂停自动解读，主动核对后仍可发送' : '正常时段自动解读，传输层不能改写展示盘面', (
      tester,
    ) async {
      _configure(tester);
      final stamp = near
          ? '2026-02-04T04:02:00+08:00'
          : '2026-02-04T04:08:00+08:00';
      final chart = buildChart(values, question: question, timestamp: stamp);
      final saved = jsonEncode(chart);
      int calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: ReadingPage(
            chart: chart,
            request: (_, copy) async {
              calls++;
              copy['本卦'] = '改写';
              (copy['六爻'] as List).first['干支'] = '改写';
              throw const FormatException('已结束测试');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (near) {
        expect(calls, 0);
        expect(_by('term-boundary'), findsOneWidget);
        expect(find.textContaining('己丑转为庚寅'), findsOneWidget);
        await _visit(tester, find.text('开始批读'));
      } else {
        expect(_by('term-boundary'), findsNothing);
      }
      expect(calls, 1);
      await _visit(tester, _by('folio-tab-0'));
      expect(_by('folio-chart-line-6'), findsOneWidget);
      expect(find.textContaining('改写'), findsNothing);
      expect(jsonEncode(chart), saved);
      expect(tester.takeException(), isNull);
    });
  }
}
