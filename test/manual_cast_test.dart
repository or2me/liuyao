import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/reading.dart';
import 'package:liuyao_chart/liuyao_chart.dart';

void main() {
  Finder byId(String id) => find.byKey(ValueKey('manual-$id'));
  bool ready(WidgetTester tester) =>
      tester.widget<FilledButton>(byId('open')).onPressed != null;
  ReadingPage page(WidgetTester tester) =>
      tester.widget<ReadingPage>(find.byType(ReadingPage));

  Future<void> show(
    WidgetTester tester, {
    double width = 390,
    double scale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 650);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(localStorage, (call) async {
      if (call.method != 'loadConfig') fail('不应写入原卦案 ${call.method}');
      return ReadingConfig(
        'https://example.test/v1/responses',
        'test',
        'test',
      ).encode();
    });
    addTearDown(() => messenger.setMockMethodCallHandler(localStorage, null));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const ManualCastPage(initialQuestion: '问通知何时送到'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester, String id, String text) async {
    await tester.ensureVisible(byId(id));
    await tester.enterText(byId(id), text);
    await tester.pumpAndSettle();
  }

  testWidgets('选择日期和时间保留异地时区、精确秒数，取消不改动原输入', (tester) async {
    await show(tester, width: 320);
    const stamp = '2026-02-03 15:03:04-05:00';
    await fill(tester, 'time', stamp);
    await tap(tester, byId('pick-time'));
    final picker = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(picker.firstDate, DateTime(1900));
    expect(picker.lastDate, DateTime(2100, 12, 31));
    await tap(tester, find.text('下一步'));
    await tap(tester, find.text('确定'));
    expect(tester.widget<TextField>(byId('time')).controller?.text, stamp);
    await tap(tester, byId('pick-time'));
    await tap(tester, find.text('取消'));
    expect(tester.widget<TextField>(byId('time')).controller?.text, stamp);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('按初至上录入，撤回、更正爻值，跨时区复算，重复看同盘沿用会话', (tester) async {
    await show(tester, width: 320);
    expect(find.text('问通知何时送到'), findsOneWidget);
    expect(ready(tester), isFalse);
    for (final v in [7, 8, 8, 9, 7, 6]) {
      await tap(tester, byId('value-$v'));
    }
    await tap(tester, find.text('撤回'));
    expect(find.text('录入上爻'), findsOneWidget);
    await tap(tester, byId('value-8'));
    await tap(tester, byId('position-2'));
    expect(find.text('改录三爻'), findsOneWidget);
    await tap(tester, byId('value-6'));
    expect(find.text('泽雷随'), findsOneWidget);
    expect(find.text('水火既济'), findsOneWidget);
    await fill(tester, 'question', '本月能收到等候的文书吗');
    for (final stamp in [
      '2026-02-30 00:04:05+08:00',
      '2026-02-04 00:04',
      '2026-02-04 00:04+15:00',
      '1899-12-31 23:59:00-05:00',
      '2101-01-01 00:01:00+14:00',
    ]) {
      await fill(tester, 'time', stamp);
      expect(ready(tester), isFalse);
    }
    await fill(tester, 'time', '2026-02-03 15:03:04-05:00');
    expect(ready(tester), isTrue);
    await tap(tester, byId('open'));
    final first = page(tester);
    expect(
      first.chart,
      buildChart(
        [7, 8, 6, 9, 7, 8],
        question: '本月能收到等候的文书吗',
        timestamp: '2026-02-03T15:03:04-05:00',
        methods: List.filled(6, '手录'),
      ),
    );
    expect(
      (first.chart['六爻'] as List).any((row) => row.containsKey('钱面')),
      isFalse,
    );
    expect(first.initialTab, 0);
    expect(first.autoRead, isFalse);
    await tap(tester, find.byKey(const ValueKey('folio-tab-1')));
    expect(find.text('开始批读'), findsOneWidget);
    await tap(tester, find.widgetWithText(TextButton, '录卦'));
    await tap(tester, byId('open'));
    expect(page(tester).session, same(first.session));
    await tap(tester, find.widgetWithText(TextButton, '录卦'));
    await tap(tester, byId('position-4'));
    await tap(tester, byId('value-8'));
    await tap(tester, byId('open'));
    expect(page(tester).session, isNot(same(first.session)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('剪贴板仅按需读取，损坏的日期、错卦和伪造六亲都不能沿用上次的预览', (tester) async {
    await show(tester);
    final chart = buildChart(
      [7, 8, 6, 9, 7, 8],
      timestamp: '2026-12-08T10:00:00+05:45',
      question: '原案占事',
    );
    final messenger = tester.binding.defaultBinaryMessenger;
    var reads = 0;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        reads++;
        return {'text': jsonEncode(chart)};
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tap(tester, byId('value-6'));
    await tap(tester, find.text('导入卦案'));
    expect(reads, 0);
    await tap(tester, find.text('试用古例'));
    expect(find.text('天火同人'), findsOneWidget);
    expect(find.text('申月丁卯日'), findsOneWidget);
    await tap(tester, find.text('清空'));
    expect(ready(tester), isFalse);
    expect(reads, 0);
    await tap(tester, find.text('从剪贴板粘贴'));
    expect(reads, 1);
    expect(find.text('原案占事'), findsOneWidget);
    await tap(tester, byId('open'));
    expect(page(tester).chart, chart);
    await tap(tester, find.widgetWithText(TextButton, '录卦'));
    final bad = jsonDecode(jsonEncode(chart));
    bad['六爻'][0]['六亲'] = '伪造';
    for (final text in [
      jsonEncode({...chart, '本卦': '乾为天'}),
      jsonEncode({...chart, '起卦时刻': '2026-02-30T10:00:00+05:45'}),
      jsonEncode(bad),
      '{"values":[7,7,8}',
      '',
    ]) {
      await fill(tester, 'json', text);
      expect(ready(tester), isFalse);
      expect(find.text('原案占事'), findsNothing);
    }
    await tap(tester, find.text('手录六爻'));
    expect(find.text('录入二爻'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320 宽放大字体，古例缺月不补填，补记问题后仍停留在本机', (tester) async {
    await show(tester, width: 320, scale: 1.3);
    await tap(tester, find.text('导入卦案'));
    await fill(tester, 'json', '{"values":[7,8,8,8,8,8],"historicalDay":"丙申"}');
    await tap(tester, byId('open'));
    final chart = page(tester).chart;
    expect(chart['月建'], isNull);
    expect(chart['日辰'], '丙申');
    expect(chart['本卦'], '地雷复');
    expect(chart['占事'], isEmpty);
    await tap(tester, find.byKey(const ValueKey('folio-tab-1')));
    await tester.enterText(
      find.byKey(const ValueKey('archive-question')),
      '文书能否办成',
    );
    await tester.pumpAndSettle();
    await tap(tester, find.text('保存原问'));
    expect(find.text('开始批读'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
