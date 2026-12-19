import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/reading.dart';
import 'package:liuyao_chart/liuyao_chart.dart';

Finder _by(String name) => find.byKey(ValueKey(name));

void main() {
  for (final different in [true, false]) {
    testWidgets('候日${different ? "不一致时核对两条依据" : "相同时不误报"}，恢复卦案不重新发送', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 560);
      tester.platformDispatcher.textScaleFactorTestValue = 1.45;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(localStorage, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(localStorage, null));
      const values = [9, 8, 8, 9, 6, 9];
      const question = '此次求婚能否议成，随后何时能有答复？';
      final chart = buildChart(
        values,
        question: question,
        historicalMonth: '卯',
        historicalDay: '乙丑',
      );
      final session = ReadingSession();
      addTearDown(session.dispose);
      final source = jsonEncode({
        '占辞': '眼下难即议成，答复还要等待。',
        '断据': [
          for (final p in [5, 6])
            {
              '爻位': p,
              '依据': {'干支': (chart['六爻'] as List)[p - 1]['干支'], '动': true},
              '角色': p == 5 ? '用神' : '主因',
              '断法': '动变',
              '作用': '待变',
            },
        ],
        '应期': different ? '五爻·变爻值日' : '上爻·冲变支日',
      });
      await tester.runAsync(
        () => session.restoreReading({
          'cast': jsonEncode([question, null, '卯', '乙丑', ...values]),
          'source': source,
          'repair': true,
        }, chart),
      );
      expect(session.savedReading?['source'], source);
      await tester.pumpWidget(
        MaterialApp(
          home: ReadingPage(
            chart: chart,
            session: session,
            initialTab: 1,
            request: (_, _) => throw StateError('不应联网'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> visit(String key) async {
        final target = _by(key);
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

      if (different) {
        for (final (day, line) in [('庚午', 6), ('甲戌', 5)]) {
          await visit('timing-link-$day');
          expect(_by('folio-chart-expanded-$line'), findsOneWidget);
          expect(_by('folio-chart-line-$line').hitTestable(), findsOneWidget);
          await visit('folio-tab-1');
        }
        expect(find.textContaining('候日有分歧'), findsOneWidget);
      } else {
        expect(_by('timing-difference'), findsNothing);
      }
      await visit('reading-line-0');
      expect(_by('folio-chart-expanded-5'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
