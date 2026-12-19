import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/reading.dart';
import 'package:liuyao_chart/liuyao_chart.dart';

Finder _key(String value) => find.byKey(ValueKey(value));

Finder _cell(int position, String value) => find.descendant(
  of: _key('folio-chart-detail-$position'),
  matching: find.text(value, findRichText: true),
);

Future<void> _open(
  WidgetTester tester,
  Map<String, Object?> chart, {
  int tab = 0,
  Size size = const Size(390, 800),
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(localStorage, (_) async => null);
  addTearDown(() => messenger.setMockMethodCallHandler(localStorage, null));
  await tester.pumpWidget(
    MaterialApp(
      home: ReadingPage(
        chart: chart,
        initialTab: tab,
        autoRead: false,
        request: (_, _) => throw StateError('核盘时不应请求模型'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _reveal(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      target,
      160,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final target = _key(key);
  await _reveal(tester, target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  const coins = [
    ['字', '字', '背'],
    ['字', '背', '背'],
    ['字', '字', '字'],
    ['背', '背', '背'],
    ['字', '字', '背'],
    ['字', '背', '背'],
  ];

  testWidgets('动爻与伏神同位时分列空破，按爻序切换并核对原始钱面', (tester) async {
    await _open(
      tester,
      buildChart(
        [7, 8, 6, 9, 7, 8],
        question: '我本月能收到等候的文书吗？',
        timestamp: '2026-12-08T10:00:47+05:45',
        coins: coins,
      ),
    );
    expect(find.text('泽雷随'), findsOneWidget);
    expect(find.text('水火既济'), findsOneWidget);
    expect(find.textContaining('10:00:47'), findsOneWidget);
    expect(find.text('UTC+05:45'), findsOneWidget);
    // Coin faces alone do not establish how the timestamp was recorded.
    expect(find.textContaining('起卦时间'), findsOneWidget);
    expect(find.textContaining('首掷时间'), findsNothing);
    expect(find.textContaining('动爻 2 处（三爻、四爻）'), findsOneWidget);
    expect(_cell(6, '应'), findsOneWidget);
    expect(_cell(4, '白虎'), findsOneWidget);
    expect(_cell(4, '父母丁亥水'), findsOneWidget);
    expect(_cell(4, '化官鬼戊申金'), findsOneWidget);
    expect(_cell(4, '伏子孙庚午火破'), findsOneWidget);
    expect(_cell(3, '世'), findsOneWidget);
    expect(_cell(1, '旬空'), findsOneWidget);

    await _tap(tester, 'folio-chart-line-4');
    expect(find.textContaining('回头生（变爻生本爻）'), findsOneWidget);
    expect(find.textContaining('背、背、背'), findsOneWidget);
    await _tap(tester, 'folio-chart-go-5');
    expect(_key('folio-chart-expanded-4'), findsNothing);
    expect(_key('folio-chart-expanded-5'), findsOneWidget);
    await _tap(tester, 'folio-chart-go-6');
    expect(_key('folio-chart-expanded-6'), findsOneWidget);
    expect(_key('folio-chart-go-7'), findsNothing);
    await _tap(tester, 'folio-chart-collapse');
    expect(_key('folio-chart-expanded-6'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('混合投掷按首掷时间排盘，说明取自本卦，原时刻与历法可展开复核', (tester) async {
    const stamp = '2026-12-08T10:00:47.123456+08:00';
    final chart = buildChart(
      [7, 8, 6, 9, 7, 8],
      timestamp: stamp,
      coins: coins,
      methods: ['手动', '手动', '自动', '自动', '自动', '自动'],
    );
    await _open(tester, chart);
    expect(find.textContaining('首掷时间  2026年12月8日  10:00:47'), findsOneWidget);
    expect(find.text('东八区'), findsOneWidget);
    expect(find.textContaining(stamp), findsNothing);
    await _tap(tester, 'folio-chart-help');
    for (final text in [
      '试读「初九 7」',
      '「九」指阳爻',
      '7 是爻值，表示少阳',
      '之卦「水火既济」',
      '世在三爻',
      '应在上爻',
      '初爻的「父母庚子水」',
    ]) {
      expect(find.textContaining(text, findRichText: true), findsOneWidget);
    }
    await tester.tap(find.byTooltip('关闭说明'));
    await tester.pumpAndSettle();
    await _tap(tester, 'folio-chart-rules');
    expect(find.textContaining(stamp), findsOneWidget);
    expect(find.text('${chart['历法']}。'), findsOneWidget);
    expect(find.textContaining('字二背三'), findsOneWidget);
    expect(find.textContaining('未记各枚钱'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('手录时间保持原时区与分钟精度，静卦不补钱面和之卦', (tester) async {
    await _open(
      tester,
      buildChart(
        [8, 7, 7, 7, 7, 7],
        timestamp: '2026-02-03T15:03-05:00',
        methods: List.filled(6, '手录'),
      ),
      size: const Size(320, 510),
      scale: 2,
    );
    expect(find.textContaining('手录起卦时间  2026年2月3日  15:03'), findsOneWidget);
    expect(find.textContaining('15:03:00'), findsNothing);
    expect(find.text('UTC-05:00'), findsOneWidget);
    expect(find.textContaining('首掷'), findsNothing);
    await _tap(tester, 'folio-chart-help');
    expect(find.textContaining('试读「初六 8」', findRichText: true), findsOneWidget);
    expect(find.textContaining('只列本卦', findRichText: true), findsOneWidget);
    await tester.tap(find.byTooltip('关闭说明'));
    await tester.pumpAndSettle();
    await _tap(tester, 'folio-chart-rules');
    expect(find.textContaining('未记各枚钱'), findsOneWidget);
    expect(find.textContaining('十二节交节换月'), findsOneWidget);
    expect(find.textContaining('民用时间零点换日'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (month, day, note) in const [
    (null, '丙申', '原案只记日辰，月建和月破留空'),
    ('寅', null, '原案只记月建，日辰、旬空和六神留空'),
    (null, null, '原案未记月建和日辰'),
  ]) {
    testWidgets('旧案不补公历时间，$note', (tester) async {
      await _open(
        tester,
        buildChart(
          [7, 8, 8, 8, 8, 8],
          historicalMonth: month,
          historicalDay: day,
        ),
      );
      expect(find.text(note), findsOneWidget);
      if (day != null) expect(find.text(day), findsOneWidget);
      if (month != null) expect(find.text(month), findsOneWidget);
      await _tap(tester, 'folio-chart-rules');
      expect(find.textContaining('原案未记公历时刻'), findsOneWidget);
      expect(find.textContaining('交节换月'), findsNothing);
      expect(find.textContaining('首掷时间'), findsNothing);
      await _tap(tester, 'folio-chart-line-1');
      if (month == null) expect(_cell(1, '月破'), findsNothing);
      if (day == null) expect(_cell(1, '旬空'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('长占问大字模式，从用神直达盘中伏神，再回解卦原处', (tester) async {
    await _open(
      tester,
      buildChart(
        [7, 8, 7, 8, 8, 7],
        question:
            '上月提交所需材料后，单位已经收到回执，并且上周五已将补充说明送到窗口，'
            '如今工作人员说要等盖章归档才能领取，还没有给出明确时间。'
            '我想知道所候公文何日能领到？',
        historicalMonth: '卯',
        historicalDay: '壬辰',
      ),
      tab: 1,
      size: const Size(320, 510),
      scale: 1.45,
    );
    final link = _key('guide-line-2');
    await _reveal(tester, link);
    await tester.tap(link);
    // Build the chart, then paint its initial scroll offset without waiting
    // for a scroll animation or manually bringing the row into view.
    await tester.pump();
    await tester.pump();
    expect(_key('folio-chart-line-2').hitTestable(), findsOneWidget);
    expect(_key('folio-chart-expanded-2'), findsOneWidget);
    expect(_cell(2, '伏父母丙午火空'), findsOneWidget);
    expect(_cell(2, '伏神 · 父母丙午火'), findsOneWidget);
    expect(find.text('六爻安静'), findsOneWidget);
    await tester.tap(_key('folio-tab-1'));
    await tester.pumpAndSettle();
    expect(link.hitTestable(), findsOneWidget);
    await tester.tap(_key('folio-tab-0'));
    await tester.pumpAndSettle();
    expect(_key('folio-chart-expanded-2'), findsOneWidget);
    expect(_key('folio-chart-line-2').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('变爻兼旬空、月破时，两个标记都附在变爻上', (tester) async {
    await _open(
      tester,
      buildChart(
        [9, 8, 8, 9, 6, 9],
        question: '此次求婚能否议成？',
        historicalMonth: '辰',
        historicalDay: '乙丑',
      ),
      size: const Size(320, 640),
    );
    final changed = _cell(5, '化妻财戊戌土空破');
    expect(changed, findsOneWidget);
    expect(tester.getSize(changed).height, lessThan(30));
    expect(_cell(5, '妻财己未土'), findsOneWidget);
    expect(_cell(5, '旬空'), findsNothing);
    expect(_cell(5, '月破'), findsNothing);
    await _tap(tester, 'folio-chart-line-5');
    expect(_cell(5, '旬空'), findsOneWidget);
    expect(_cell(5, '月破'), findsOneWidget);
  });

  testWidgets('窄屏两倍字号可复核化空、月破并打开卦盘说明', (tester) async {
    await _open(
      tester,
      buildChart(
        [9, 8, 8, 9, 6, 9],
        question: '此次求婚能否议成？',
        historicalMonth: '卯',
        historicalDay: '乙丑',
      ),
      size: const Size(320, 510),
      scale: 2,
    );
    expect(_cell(5, '化妻财戊戌土空'), findsOneWidget);
    expect(_cell(4, '月破'), findsOneWidget);
    await _tap(tester, 'folio-chart-line-5');
    expect(_cell(5, '旬空'), findsOneWidget);
    await _tap(tester, 'folio-chart-help');
    final explanation = find.textContaining('空指旬空', findRichText: true);
    await _reveal(tester, explanation);
    expect(explanation.hitTestable(), findsOneWidget);
    expect(find.byTooltip('关闭说明').hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('关闭说明'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('关闭说明'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
