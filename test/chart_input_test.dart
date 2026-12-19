import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao_chart/chart_input.dart';
import 'package:liuyao_chart/liuyao_chart.dart';

void main() {
  const values = [7, 8, 6, 9, 7, 8];
  const time = '2026-12-08T00:25:08+08:00';
  final coins = [
    for (final value in values)
      List.generate(3, (i) => i < value - 6 ? '背' : '字'),
  ];
  final methods = ['手动', '手动', '自动', '自动', '自动', '自动'];
  Map<String, dynamic> phone() => jsonDecode(
    jsonEncode(
      buildChart(
        values,
        question: '请问书面通知何时能收到？',
        timestamp: time,
        coins: coins,
        methods: methods,
      ),
    ),
  ) as Map<String, dynamic>;

  test('手机完整卦案、原始爻值、仅钱面都能复算', () {
    final json = phone();
    expect(verifyChartInput(json), json);
    expect(
      verifyChartInput({'values': values, 'timestamp': time}),
      buildChart(values, timestamp: time),
    );
    final fromCoins = verifyChartInput({'coins': coins, 'timestamp': time});
    expect(fromCoins['本卦'], '泽雷随');
    expect(fromCoins['之卦'], '水火既济');
    expect(fromCoins, buildChart(values, timestamp: time, coins: coins));
    final rows = [
      for (final (i, row) in coins.indexed) {'爻位': i + 1, '钱面': row},
    ];
    expect(verifyChartInput({'六爻': rows, '起卦时刻': time}), fromCoins);
  });

  test('原地民用年界内，即使换算到 UTC 或东八区跨界仍可排盘复算', () {
    for (final (stamp, year, month, day) in const [
      ('1900-01-01T00:00:00+14:00', '己亥', '丙子', '甲戌'),
      ('2100-12-31T23:59:59.999999-12:00', '庚申', '戊子', '丁未'),
    ]) {
      final raw = {'values': values, 'timestamp': stamp};
      final chart = verifyChartInput(raw);
      expect(chart['起卦时刻'], stamp);
      expect([chart['年柱'], chart['月建'], chart['日辰']], [year, month, day]);
      expect(verifyChartInput(jsonDecode(jsonEncode(chart))), chart);
    }
    expect(civilTimeAt('2000-02-29T23:59:59+05:45').day, 29);
    for (final year in [1900, 2100]) {
      expect(
        () => verifyChartInput({
          'values': values,
          'timestamp': '$year-02-29T00:00Z',
        }),
        throwsFormatException,
      );
    }
  });

  test('不把超界古代公历交给混合历法，也不阻挡直接输入古例月日', () {
    final rangeError = throwsA(
      isA<FormatException>().having(
        (e) => e.message,
        '年份提示',
        allOf(contains('1900'), contains('2100')),
      ),
    );
    for (final stamp in [
      '0000-01-01T00:00:00Z',
      '0999-12-31T23:59:59Z',
      '1582-10-09T00:00:00Z',
      '1899-12-31T23:59:59-12:00',
      '2101-01-01T00:00:00+14:00',
      '9999-12-31T23:59:59Z',
    ]) {
      expect(() => civilTimeAt(stamp), rangeError);
      expect(() => buildChart(values, timestamp: stamp), rangeError);
      expect(
        () => verifyChartInput({'values': values, '起卦时刻': stamp}),
        rangeError,
      );
    }
    expect(
      () => civilTimeAt('1899-12-31T23:59:59'),
      throwsA(
        isA<FormatException>().having((e) => e.message, '缺少偏移', contains('时区')),
      ),
    );
    final old = verifyChartInput({
      'values': values,
      'historicalDay': '甲午',
      'historicalMonth': '申',
    });
    expect(old['起卦时刻'], isNull);
    expect(old['日辰'], '甲午');
    expect(verifyChartInput(old), old);
  });

  test('修改钱面输入不影响已生成卦案', () {
    final mutable = [
      for (final row in coins) [...row],
    ];
    final chart = buildChart(values, coins: mutable);
    mutable.first[0] = '字';
    expect(verifyChartInput(chart), chart);
    expect((chart['六爻'] as List).first['钱面'], coins.first);
  });

  test('损坏的钱面、数字和爻位只报告输入错误，不透出 Dart 类型异常', () {
    for (final bad in <Object?>[
      null,
      3,
      {},
      false,
      [],
      '123456',
      {'values': '786978'},
      {'values': values, '六爻': null},
      {
        'values': [7, 8, 6, 9, 7],
      },
      {
        'values': [7, 8, 6, 9, 7, 8.0],
      },
      {
        'values': [7, 8, 6, 9, 7, '8'],
      },
      {
        'values': [7, 8, 6, 9, 7, 5],
      },
      {
        'coins': [
          ...coins.skip(1),
          ['正', '反', '正'],
        ],
      },
      {
        'coins': [
          ...coins.skip(1),
          [0, 0, 1],
        ],
      },
      {
        'coins': [...coins.skip(1), null],
      },
      {
        'coins': [...coins.skip(1), 1],
      },
      {'coins': coins.skip(1).toList()},
      {
        '六爻': [
          for (var i = 1; i <= 6; i++)
            {'爻位': i, '爻值': 7, if (i == 1) '方式': '手动'},
        ],
      },
      {
        '六爻': [
          for (var i = 1; i <= 6; i++) {'爻位': i, '爻值': 7, '方式': ''},
        ],
      },
      {
        '六爻': [
          for (var i = 1; i <= 6; i++) {'爻位': i, '爻值': 7, '方式': false},
        ],
      },
      {
        '六爻': [
          for (var i = 1; i <= 6; i++)
            {
              '爻位': i,
              '爻值': 7,
              if (i == 3) '钱面': ['字', '背', '字'],
            },
        ],
      },
      {
        '六爻': [
          for (var i = 1; i <= 6; i++) {'爻位': 7 - i, '爻值': 7},
        ],
      },
      {
        '六爻': [1, 2, 3, 4, 5, 6],
      },
      {'values': values, 'timestamp': false},
      {'values': values, 'historicalDay': 12},
    ]) {
      expect(
        () => verifyChartInput(bad),
        throwsFormatException,
        reason: '$bad',
      );
    }
  });

  test('交叉输入不许悄悄覆盖另一份记录，原卦的版本、历法与衍生字段都要核对', () {
    final chart = phone();
    for (final changed in [
      {'版本': 2},
      {'版本': 1.0},
      {'历法': '子初换日'},
      {'爻序': '上至初'},
      {'question': '改了问题'},
      {'timestamp': '2026-12-08T15:00:00+08:00'},
      {'historicalMonth': '寅'},
      {'日辰': '甲子'},
      {'世爻': 2},
      {'之卦': null},
      {'月建': '子'},
      {'本卦码': 1},
      {
        '旬空': ['戌', '亥'],
      },
      {
        '次日起十二日干支': ['丁巳'],
      },
      {
        '动变三合候选': ['申子辰'],
      },
      {
        'values': [7, 7, 7, 7, 7, 7],
      },
      {
        'coins': [coins[0].reversed.toList(), ...coins.skip(1)],
      },
    ]) {
      expect(
        () => verifyChartInput({...chart, ...changed}),
        throwsFormatException,
        reason: '$changed',
      );
    }
    for (final changes in [
      {'爻位': 1.0},
      {'不存在的爻位标记': null},
      {'爻值': 8},
      {'动': true},
      {'六亲': '妻财'},
      {'干支': '庚午'},
      {
        '变爻': {'干支': '戊辰'},
      },
      {'月破': true},
      {
        '本爻月日': {'月令': '克爻'},
      },
      {'六神': '青龙'},
    ]) {
      final data = phone();
      ((data['六爻'] as List).first as Map).addAll(changes);
      expect(
        () => verifyChartInput(data),
        throwsFormatException,
        reason: '$changes',
      );
    }
  });

  test('旧版土爻日月双冲提示只在事实齐全时移除，不放过伪造的候日', () {
    final current = buildChart(
      [7, 7, 7, 7, 7, 7],
      historicalMonth: '辰',
      historicalDay: '戊辰',
    );
    final legacy = jsonDecode(jsonEncode(current)) as Map;
    final row = (legacy['六爻'] as List).last as Map;
    expect(row['月破'], isTrue);
    expect(row['旬空'], isTrue);
    final facts = row['本爻月日'] as Map;
    expect(facts.containsKey('日冲提要'), isFalse);
    facts['日冲提要'] = '此爻得月比扶或生助，旬空遇本日冲，先审本日冲空起用';
    expect(verifyChartInput(legacy), current);
    facts['下次值日'] = '庚午';
    expect(() => verifyChartInput(legacy), throwsFormatException);
  });
}
