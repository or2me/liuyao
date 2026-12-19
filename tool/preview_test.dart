// Render local phone-size QA previews with Windows fonts and a public question.
// scripts/test-host.ps1 tool/preview_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/casting.dart';
import 'package:liu_yao/reading.dart';
import 'package:liu_yao/tabletop.dart';
import 'package:liuyao_chart/liuyao_chart.dart';

void main() {
  testWidgets('公开示例 · 手机预览', (tester) async {
    final frames = GlobalKey();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final output = Directory(
      Directory.current.path.contains('host-tests-')
          ? '../preview'
          : 'build/preview',
    );
    await tester.runAsync(() async {
      await output.create(recursive: true);
      for (final (name, file) in [
        ('serif', 'simsun.ttc'),
        ('Roboto', 'msyh.ttc'),
        ('monospace', 'msyh.ttc'),
        ('Ahem', 'msyh.ttc'),
        ('MaterialIcons', null),
      ]) {
        final bytes = file == null
            ? await rootBundle.load('fonts/MaterialIcons-Regular.otf')
            : ByteData.sublistView(
                await File('C:/Windows/Fonts/$file').readAsBytes(),
              );
        await (FontLoader(name)..addFont(Future.value(bytes))).load();
      }
    });
    Future<void> save(String frame) async {
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final surface =
            frames.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final picture = await surface.toImage(pixelRatio: 2);
        final bytes = await picture.toByteData(format: ui.ImageByteFormat.png);
        await File('${output.path}/$frame.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        picture.dispose();
      });
    }

    Future<void> show(Widget page) async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: frames,
          child: MaterialApp(
            key: UniqueKey(),
            debugShowCheckedModeBanner: false,
            locale: const Locale('zh', 'CN'),
            supportedLocales: const [Locale('zh', 'CN')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: ThemeData.dark().copyWith(
              scaffoldBackgroundColor: const Color(0xff1a1410),
            ),
            home: page,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    String? session;
    String? previewConfig;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(localStorage, (call) async {
      if (call.method == 'loadSession') return session;
      if (call.method == 'loadConfig') return previewConfig;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(localStorage, null));
    await show(const SizedBox.shrink());
    await tester.runAsync(() async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final context = tester.element(find.byType(ScaffoldMessenger));
      for (final asset in manifest.listAssets().where(
        (a) => a.startsWith('assets/tabletop/'),
      )) {
        await preloadTabletop(asset, context);
      }
    });
    Future<void> desk() async {
      final controller = CastingController(onPulse: (_) {}, onCast: () {});
      addTearDown(controller.dispose);
      await show(TabletopPage(controller: controller));
    }

    await desk();
    await save('01-question');
    await tester.tap(find.byTooltip('换案景'));
    await save('12-scene-picker');
    await tester.tap(find.byTooltip('取消换景'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('拿证件'));
    await save('13-example');
    await tester.pumpAndSettle();
    await tester.tap(find.text('自己摇'));
    await save('02-desk');
    const question = '我本月能收到等候的文书吗？';
    const timestamp = '2026-12-08T10:00:00+08:00';
    const values = [7, 8, 6, 9, 7, 8];
    session = jsonEncode({
      'question': question,
      'timestamp': timestamp,
      'lines': [
        for (final value in values.take(4))
          {'coins': List.generate(3, (i) => i < value - 6)},
      ],
    });
    await desk();
    await save('03-progress');
    final chart = buildChart(values, question: question, timestamp: timestamp);
    await show(
      ReadingPage(
        chart: chart,
        initialTab: 1,
        request: (_, _) async => throw StateError('offline'),
      ),
    );
    await save('04-offline');
    await tester.tap(find.text('卦盘'));
    await save('05-chart');
    await tester.tap(find.byKey(const ValueKey('folio-chart-line-4')));
    await save('06-detail');
    // This is a fixed demonstration of the structured reply UI, with no API.
    final preview = ReadingSession();
    addTearDown(preview.dispose);
    await tester.runAsync(
      () => preview.restoreReading({
        'cast': jsonEncode([
          question,
          timestamp,
          chart['月建'],
          chart['日辰'],
          ...values,
        ]),
        'repair': false,
        'source': jsonEncode({
          '占辞': '文书有望收到，但本月能否到手还有变数。',
          '断据': [
            {
              '爻位': 4,
              '依据': {'干支': '丁亥', '动': true},
              '断法': '取用',
              '角色': '用神',
              '作用': '待变',
            },
            {
              '爻位': 4,
              '依据': {'干支': '丁亥', '动': true},
              '断法': '动变',
              '角色': '主因',
              '作用': '有利',
            },
            {
              '爻位': 1,
              '依据': {'干支': '庚子', '动': false},
              '断法': '月日',
              '角色': '反证',
              '作用': '受阻',
            },
          ],
          '简析': {
            '主据': 2,
            '参照': 3,
            '理由': '对文书有利的变化还在，但你这边要拿到文件仍有阻力。即使先收到回复，也未必能赶在本月领到。',
            '观察': '留意对方有没有给出可以领取的明确时间。',
          },
          '应期': null,
        }),
      }, chart),
    );
    await show(
      ReadingPage(
        chart: chart,
        session: preview,
        request: (_, _) async => throw StateError('offline'),
      ),
    );
    expect(find.text('文书有望收到，但本月能否到手还有变数。'), findsOneWidget);
    await save('07-example-reading');
    await tester.tap(find.text('专业详解'));
    await save('07-detailed');
    await tester.tap(find.byTooltip('模型设置'));
    await save('08-settings');
    await tester.tap(find.text('DeepSeek'));
    await save('08-choose');
    await tester.tap(find.text('国际厂商'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OpenAI').last);
    await save('08-official');
    await tester.tap(find.text('自定义 API'));
    await save('08-custom');
    previewConfig = ReadingConfig(
      ReadingConfig.deepSeekEndpoint,
      ReadingConfig.deepSeekModel,
      'preview-only',
    ).encode();
    await show(
      ReadingPage(
        chart: chart,
        autoRead: false,
        request: (_, _) async => fail('设置预览不应发起请求'),
      ),
    );
    await tester.tap(find.byTooltip('模型设置'));
    await save('08-configured');
    previewConfig = null;
    // Reproduce the two different timing selections with public inputs.
    // This is a UI fixture. Neither the phone nor a model is contacted.
    const caseQuestion = '此次求婚能否议成，随后何时能有答复？';
    const caseValues = [9, 8, 8, 9, 6, 9];
    final comparisonChart = buildChart(
      caseValues,
      question: caseQuestion,
      historicalMonth: '卯',
      historicalDay: '乙丑',
    );
    final comparison = ReadingSession();
    addTearDown(comparison.dispose);
    await tester.runAsync(
      () => comparison.restoreReading({
        'cast': jsonEncode([caseQuestion, null, '卯', '乙丑', ...caseValues]),
        'repair': false,
        'source': jsonEncode({
          '占辞': '眼下难即议成，对方多有阻滞。回话可迟，正式应允尚难落定。',
          '断据': [
            {
              '爻位': 5,
              '依据': {'干支': '己未', '动': true},
              '断法': '动变',
              '角色': '用神',
              '作用': '待变',
            },
            {
              '爻位': 2,
              '依据': {'干支': '庚寅', '动': false},
              '断法': '世应',
              '角色': '主因',
              '作用': '受阻',
            },
          ],
          '应期': '五爻·变爻值日',
        }),
      }, comparisonChart),
    );
    await show(
      ReadingPage(
        chart: comparisonChart,
        session: comparison,
        request: (_, _) async => throw StateError('offline'),
      ),
    );
    expect(find.byKey(const ValueKey('timing-difference')), findsOneWidget);
    await save('09-candidates');
    await tester.ensureVisible(find.byKey(const ValueKey('timing-link-庚午')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('timing-link-庚午')));
    await save('10-source');
    expect(
      find.byKey(const ValueKey('folio-chart-expanded-6')),
      findsOneWidget,
    );
    // Optional public regression pack. Replay the phone's words and fact
    // selections; compare the entire technical text through the copy action.
    final prefix = Directory.current.path.contains('host-tests-')
        ? '../../'
        : '';
    final archive = File('${prefix}design/liuyao-v13/五卦实测.json');
    if (archive.existsSync()) {
      final data = jsonDecode(archive.readAsStringSync()) as Map;
      const selection = {
        'A': ([(6, '动变', '待变'), (6, '取用', '受阻')], '上爻·变爻值日'),
        'B': ([(2, '飞伏', '待变'), (2, '取用', '受阻')], '二爻·伏神值日'),
        'C': ([(2, '取用', '待变'), (5, '动变', '有利')], null),
        'D': ([(5, '动变', '待变'), (6, '动变', '受阻'), (2, '取用', '受阻')], '上爻·冲变支日'),
        'E': ([(3, '取用', '有利'), (3, '世应', '受阻'), (4, '取用', '中性')], '三爻·本日冲空'),
      };
      String copied = '';
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = call.arguments['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      for (final item in data['记录'] as List) {
        final q = item['输入'];
        final id = item['标识'];
        final response = item['手机返回'];
        final (evidence, timing) = selection[id]!;
        final scores = (q['values'] as List).cast<int>();
        final c = buildChart(
          scores,
          question: q['question'],
          historicalDay: q['historicalDay'],
          historicalMonth: q['historicalMonth'],
        );
        final replay = ReadingSession();
        addTearDown(replay.dispose);
        final source = jsonEncode({
          '占辞': response['占辞'],
          '应期': timing,
          '简析': {
            for (final key in ['主据', '参照', '理由', '观察']) key: response[key],
          },
          '断据': [
            for (final (i, (position, kind, effect)) in evidence.indexed)
              {
                '爻位': position,
                '依据': {
                  for (final field in ['干支', '动'])
                    field: (c['六爻'] as List)[position - 1][field],
                },
                '角色': const ['用神', '主因', '反证'][i],
                '断法': kind,
                '作用': effect,
              },
          ],
        });
        await tester.runAsync(
          () => replay.restoreReading({
            'cast': jsonEncode([
              q['question'],
              null,
              c['月建'],
              c['日辰'],
              ...scores,
            ]),
            'repair': response['经纠正'],
            'source': source,
          }, c),
        );
        expect(replay.savedReading?['source'], source, reason: '回放 $id');
        await show(
          ReadingPage(
            chart: c,
            session: replay,
            request: (_, _) async => throw StateError('禁止联网'),
          ),
        );
        await save('11-reading-$id');
        final copy = find.text('复制解卦');
        await tester.scrollUntilVisible(
          copy,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        copied = '';
        await tester.tap(copy);
        await tester.pumpAndSettle();
        for (final part in [
          response['占辞'],
          response['理由'],
          response['观察'],
          response['取用'],
          response['应期'] ?? '应期  未定',
          ...response['断据'] as List,
        ]) {
          expect(copied, contains(part), reason: '核对 $id');
        }
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
