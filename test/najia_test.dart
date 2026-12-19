import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao_chart/liuyao_chart.dart';

void main() {
  test('离线逐案复核《增删卜易》十三例的本卦、之卦、世应和明动', () {
    final book =
        jsonDecode(File('test/fixtures/增删卜易盲测.json').readAsStringSync()) as Map;
    final cases = book['cases'] as List;
    expect(cases, hasLength(13));
    for (final example in cases) {
      final chart = buildChart(
        (example['values'] as List).cast<int>(),
        question: example['question'] as String,
        historicalMonth: example['historicalMonth'] as String,
        historicalDay: example['historicalDay'] as String,
      );
      final ref = example['reference'] as Map;
      expect(
        [
          chart['本卦'],
          chart['之卦'],
          chart['世爻'],
          chart['应爻'],
          [
            for (final line in rows(chart))
              if (line['动'] == true) line['爻位'],
          ],
        ],
        [
          ref['primary'],
          ref['changed'],
          ref['hostLine'],
          ref['guestLine'],
          ref['movingLines'],
        ],
        reason: example['id'] as String,
      );
    }
  });

  test('六十四卦取用均能核到本爻或本宫伏神，已现六亲不重复取伏', () {
    for (var mask = 0; mask < 64; mask++) {
      final chart = buildChart(
        List.generate(6, (i) => mask & (1 << i) == 0 ? 8 : 7),
      );
      final visible = rows(chart).map((row) => row['六亲']).toSet();
      final hidden = {
        for (final row in rows(chart))
          if (row['伏神'] case final Map line) line['六亲'],
      };
      expect(visible.intersection(hidden), isEmpty);
      expect({...visible, ...hidden}, {'妻财', '兄弟', '子孙', '官鬼', '父母'});
    }
  });

  test('八种钱面及四种爻值', () {
    const expected = [6, 7, 7, 8, 7, 8, 8, 9];
    for (var mask = 0; mask < 8; mask++) {
      final faces = List.generate(3, (i) => (mask & (1 << i)) == 0 ? '字' : '背');
      expect(coinValue(faces), expected[mask]);
    }
    expect(() => coinValue(['背', '正', '字']), throwsFormatException);
  });

  test('独立文王卦序表核对全部 4096 种本卦、之卦和动爻', () {
    const wenWangMasks = [
      63,
      0,
      17,
      34,
      23,
      58,
      2,
      16,
      55,
      59,
      7,
      56,
      61,
      47,
      4,
      8,
      25,
      38,
      3,
      48,
      41,
      37,
      32,
      1,
      57,
      39,
      33,
      30,
      18,
      45,
      28,
      14,
      60,
      15,
      40,
      5,
      53,
      43,
      20,
      10,
      35,
      49,
      31,
      62,
      24,
      6,
      26,
      22,
      29,
      46,
      9,
      36,
      52,
      11,
      13,
      44,
      54,
      27,
      50,
      19,
      51,
      12,
      21,
      42,
    ];
    const wenWangNames = [
      '乾为天',
      '坤为地',
      '水雷屯',
      '山水蒙',
      '水天需',
      '天水讼',
      '地水师',
      '水地比',
      '风天小畜',
      '天泽履',
      '地天泰',
      '天地否',
      '天火同人',
      '火天大有',
      '地山谦',
      '雷地豫',
      '泽雷随',
      '山风蛊',
      '地泽临',
      '风地观',
      '火雷噬嗑',
      '山火贲',
      '山地剥',
      '地雷复',
      '天雷无妄',
      '山天大畜',
      '山雷颐',
      '泽风大过',
      '坎为水',
      '离为火',
      '泽山咸',
      '雷风恒',
      '天山遁',
      '雷天大壮',
      '火地晋',
      '地火明夷',
      '风火家人',
      '火泽睽',
      '水山蹇',
      '雷水解',
      '山泽损',
      '风雷益',
      '泽天夬',
      '天风姤',
      '泽地萃',
      '地风升',
      '泽水困',
      '水风井',
      '泽火革',
      '火风鼎',
      '震为雷',
      '艮为山',
      '风山渐',
      '雷泽归妹',
      '雷火丰',
      '火山旅',
      '巽为风',
      '兑为泽',
      '风水涣',
      '水泽节',
      '风泽中孚',
      '雷山小过',
      '水火既济',
      '火水未济',
    ];
    final names = Map.fromIterables(wenWangMasks, wenWangNames);
    expect(names.length, 64);
    final classics = jsonDecode(
      File('.agents/skills/liuyao-jiegua/references/周易经文.json')
          .readAsStringSync(),
    ) as Map;
    expect(classics.keys, unorderedEquals(wenWangNames));
    for (final text in classics.values.cast<Map>()) {
      expect(text['lines'], hasLength(6));
      expect(text['judgment'], isNotEmpty);
    }
    for (var sample = 0; sample < 4096; sample++) {
      final values = List.generate(
        6,
        (i) => 6 + (sample ~/ [1, 4, 16, 64, 256, 1024][i]) % 4,
      );
      var before = 0;
      var after = 0;
      final moving = <int>[];
      for (var i = values.length - 1; i >= 0; i--) {
        before = before * 2 + const [0, 1, 0, 1][values[i] - 6];
        after = after * 2 + const [1, 1, 0, 0][values[i] - 6];
        if (const [6, 9].contains(values[i])) moving.insert(0, i + 1);
      }
      final chart = buildChart(values);
      expect(chart['本卦'], names[before], reason: '$values');
      expect(
        chart['之卦'],
        moving.isEmpty ? null : names[after],
        reason: '$values',
      );
      expect(
        rows(chart).where((row) => row['动'] == true).map((row) => row['爻位']),
        moving,
      );
    }
  });

  test('独立八宫表核对卦宫与世应', () {
    const banks = {
      '乾宫金': ['乾为天', '天风姤', '天山遁', '天地否', '风地观', '山地剥', '火地晋', '火天大有'],
      '兑宫金': ['兑为泽', '泽水困', '泽地萃', '泽山咸', '水山蹇', '地山谦', '雷山小过', '雷泽归妹'],
      '离宫火': ['离为火', '火山旅', '火风鼎', '火水未济', '山水蒙', '风水涣', '天水讼', '天火同人'],
      '震宫木': ['震为雷', '雷地豫', '雷水解', '雷风恒', '地风升', '水风井', '泽风大过', '泽雷随'],
      '巽宫木': ['巽为风', '风天小畜', '风火家人', '风雷益', '天雷无妄', '火雷噬嗑', '山雷颐', '山风蛊'],
      '坎宫水': ['坎为水', '水泽节', '水雷屯', '水火既济', '泽火革', '雷火丰', '地火明夷', '地水师'],
      '艮宫土': ['艮为山', '山火贲', '山天大畜', '山泽损', '火泽睽', '天泽履', '风泽中孚', '风山渐'],
      '坤宫土': ['坤为地', '地雷复', '地泽临', '地天泰', '雷天大壮', '泽天夬', '水天需', '水地比'],
    };
    for (var mask = 0; mask < 64; mask++) {
      final chart = buildChart(
        List.generate(6, (i) => mask & (1 << i) == 0 ? 8 : 7),
      );
      final bank = banks.entries.singleWhere(
        (item) => item.value.contains(chart['本卦']),
      );
      final order = bank.value.indexOf(chart['本卦'] as String);
      expect(chart['卦宫'], bank.key);
      expect(chart['世爻'], const [6, 1, 2, 3, 4, 5, 4, 3][order]);
      expect(chart['应爻'], const [3, 4, 5, 6, 1, 2, 1, 6][order]);
      expect(
        chart['宫序'],
        const ['本宫', '一世', '二世', '三世', '四世', '五世', '游魂', '归魂'][order],
      );
    }
  });

  test('六冲十卦、六合八卦依初四二五三上核对，之卦单独取类', () {
    const clashing = {
      '乾为天',
      '坤为地',
      '震为雷',
      '巽为风',
      '坎为水',
      '离为火',
      '艮为山',
      '兑为泽',
      '天雷无妄',
      '雷天大壮',
    };
    const harmonious = {'天地否', '地天泰', '雷地豫', '地雷复', '水泽节', '泽水困', '火山旅', '山火贲'};
    final actual = <String, Set<String>>{};
    for (var mask = 0; mask < 64; mask++) {
      final chart = buildChart(
        List.generate(6, (i) => mask & (1 << i) == 0 ? 8 : 7),
      );
      if (chart['卦性'] case final String relation) {
        actual.putIfAbsent(relation, () => {}).add(chart['本卦'] as String);
      }
      expect(chart['之卦卦性'], isNull);
    }
    expect(actual, {'六冲': clashing, '六合': harmonious});

    final change = buildChart([7, 7, 7, 9, 9, 9]);
    expect(change['本卦'], '乾为天');
    expect(change['卦性'], '六冲');
    expect(change['之卦'], '地天泰');
    expect(change['之卦卦性'], '六合');
  });

  test('古籍卦例核对纳甲、月日、旬空、回头克、化爻六亲与飞伏', () {
    final money = buildChart(
      [7, 7, 7, 7, 8, 7],
      historicalMonth: '寅',
      historicalDay: '庚戌',
    );
    expect(money['旬空'], ['寅', '卯']);
    expect((money['次日起十二日干支'] as List).take(4), ['辛亥', '壬子', '癸丑', '甲寅']);
    expect(money['世爻'], 3);
    expect(rows(money).map((row) => row['干支']), [
      '甲子',
      '甲寅',
      '甲辰',
      '己酉',
      '己未',
      '己巳',
    ]);
    expect(rows(money)[1], containsPair('六亲', '妻财'));
    expect(rows(money)[1], containsPair('旬空', true));
    final visit = buildChart(
      [8, 7, 9, 8, 8, 7],
      historicalMonth: '酉',
      historicalDay: '丙寅',
    );
    expect(visit['本卦'], '山风蛊');
    expect(visit['之卦'], '山水蒙');
    expect(rows(visit)[2]['变爻'], containsPair('回头', '克'));
    expect(rows(visit)[2]['变爻'], containsPair('六亲', '子孙'));
    expect(rows(visit)[2]['变爻'], containsPair('干支', '戊午'));
    expect(rows(visit)[2]['变爻月日'], containsPair('下次冲变支日', '丙子'));
    final child = buildChart([8, 8, 7, 7, 7, 7]);
    expect(rows(child).first['伏神'], containsPair('干支', '甲子'));
    expect(rows(child).first['伏神'], containsPair('六亲', '子孙'));
    final promotion = buildChart(
      [6, 8, 9, 8, 8, 7],
      historicalMonth: '寅',
      historicalDay: '丙申',
    );
    expect(promotion['本卦'], '艮为山');
    expect((promotion['动变三合候选'] as List).single, contains('申子辰合水'));
    expect(promotion['之卦'], '山雷颐');
    expect(rows(promotion).last, containsPair('干支', '丙寅'));
    expect(rows(promotion).last, containsPair('世应', '世'));
  });

  test('月日冲合与旬空各归本位，化进与回头生克分列', () {
    final money = buildChart(
      [7, 8, 8, 8, 7, 7],
      historicalMonth: '巳',
      historicalDay: '戊戌',
    );
    expect(rows(money)[2]['本爻月日'], {
      '月令': '生爻',
      '日辰': '六冲、同五行',
      '旬空': true,
      '下次值日': '甲辰',
      '日冲提要': '此爻得月比扶或生助，旬空遇本日冲，先审本日冲空起用',
    });
    final exam = buildChart(
      [8, 7, 7, 7, 6, 8],
      historicalMonth: '申',
      historicalDay: '癸卯',
    );
    expect(rows(exam)[4]['同位动变'], ['化进']);
    final letter = buildChart(
      [7, 8, 7, 8, 8, 7],
      historicalMonth: '卯',
      historicalDay: '壬辰',
    );
    expect(rows(letter)[1]['伏神月日'], containsPair('旬空', true));
    expect(rows(letter)[1]['本爻月日'], containsPair('旬空', false));
  });

  test('交节跟随绝对时刻，日辰跟随所记零点', () {
    final before = calendarAt('2026-02-04T04:01:00+08:00');
    expect(before, containsPair('年柱', '乙巳'));
    expect(before, containsPair('月建', '己丑'));
    for (final timestamp in [
      '2026-02-04T04:03:00+08:00',
      '2026-02-03T20:03:00Z',
      '2026-02-03T15:03:00-05:00',
    ]) {
      final after = calendarAt(timestamp);
      expect(after, containsPair('年柱', '丙午'));
      expect(after, containsPair('月建', '庚寅'));
      expect(buildChart([7, 8, 6, 9, 7, 8], timestamp: timestamp)['年柱'], '丙午');
    }
    expect(
      buildChart(
        [7, 8, 6, 9, 7, 8],
        historicalMonth: '寅',
        historicalDay: '庚戌',
      )['年柱'],
      isNull,
    );
    expect(calendarAt('2026-12-07T23:59:00+08:00')['日辰'], '乙卯');
    expect(calendarAt('2026-12-08T00:00:00+08:00')['日辰'], '丙辰');
    expect(calendarAt('2026-12-07T16:00:00Z')['日辰'], '乙卯');
    expect(() => calendarAt('2026-12-07T16:00:00'), throwsFormatException);
  });

  test('日期溢出、非法时区或干支错配不能生成看似合法的盘', () {
    for (final stamp in [
      '2026-02-29T00:00:00+08:00',
      '2026-04-31T12:00:00Z',
      '2026-04-30T24:00:00Z',
      '2026-04-30T23:60:00-05:00',
      '2026-04-30T23:00:60+08:00',
      '2026-12-08T10:00:00+14:01',
    ]) {
      expect(() => calendarAt(stamp), throwsFormatException, reason: stamp);
    }
    expect(
      civilTimeAt('2024-02-29T23:59:58.321-05:30'),
      DateTime.utc(2024, 2, 29, 23, 59, 58, 321),
    );
    for (final month in ['甲丑', '错戌', '甲子寅', '']) {
      expect(
        () => buildChart([7, 8, 6, 9, 7, 8], historicalMonth: month),
        throwsFormatException,
        reason: month,
      );
    }
  });
}

List<Map> rows(Map chart) => (chart['六爻'] as List).cast<Map>();
