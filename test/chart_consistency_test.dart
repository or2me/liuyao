import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:liuyao_chart/chart_input.dart';
import 'package:liuyao_chart/liuyao_chart.dart';

// The eight pure hexagrams in bottom-up order, not indexed by the app's
// trigram codes. A mixed figure takes the lower/upper three entries separately.
const _jia = {
  '乾': '甲子甲寅甲辰壬午壬申壬戌',
  '兑': '丁巳丁卯丁丑丁亥丁酉丁未',
  '离': '己卯己丑己亥己酉己未己巳',
  '震': '庚子庚寅庚辰庚午庚申庚戌',
  '巽': '辛丑辛亥辛酉辛未辛巳辛卯',
  '坎': '戊寅戊辰戊午戊申戊戌戊子',
  '艮': '丙辰丙午丙申丙戌丙子丙寅',
  '坤': '乙未乙巳乙卯癸丑癸亥癸酉',
};
const _elements = {'木': '寅卯', '火': '巳午', '土': '辰戌丑未', '金': '申酉', '水': '亥子'};
const _generates = {'木': '火', '火': '土', '土': '金', '金': '水', '水': '木'};
const _controls = {'木': '土', '火': '金', '土': '水', '金': '木', '水': '火'};

String _element(String branch) =>
    _elements.entries.singleWhere((pair) => pair.value.contains(branch)).key;

String _relative(String palace, String line) {
  if (palace == line) return '兄弟';
  if (_controls[palace] == line) return '妻财';
  if (_controls[line] == palace) return '官鬼';
  return _generates[palace] == line ? '子孙' : '父母';
}

Map<String, String> _line(
  String trigrams,
  int i,
  String palace, [
  String? original,
]) {
  final frame = _jia[i < 3 ? trigrams[1] : trigrams[0]]!;
  final sign = frame.substring(2 * i, 2 * i + 2);
  final element = _element(sign[1]);
  return {
    '干支': sign,
    '地支': sign[1],
    '五行': element,
    '六亲': _relative(palace, element),
    if (_generates[element] == original) '回头': '生',
    if (_controls[element] == original) '回头': '克',
  };
}

const _stems = '甲乙丙丁戊己庚辛壬癸';
const _branches = '子丑寅卯辰巳午未申酉戌亥';
String _pillar(int i) => _stems[i % 10] + _branches[i % 12];

List<Map<String, Object?>> _rows(Map chart) =>
    chart['六爻'] as List<Map<String, Object?>>;

// The first 寅 month follows the five-stem rule. "turn" counts the 节
// passed in the calendar year, starting with 小寒. A 中气 cannot change it.
Map<String, String> _yearMonth(int calendarYear, int turn) {
  const firstStem = {
    '甲': '丙',
    '己': '丙',
    '乙': '戊',
    '庚': '戊',
    '丙': '庚',
    '辛': '庚',
    '丁': '壬',
    '壬': '壬',
    '戊': '甲',
    '癸': '甲',
  };
  final year = _pillar(calendarYear - (turn < 2 ? 1 : 0) - 1984);
  final ordinal = (turn - 2) % 12;
  final month =
      _stems[(_stems.indexOf(firstStem[year[0]]!) + ordinal) % 10] +
      '寅卯辰巳午未申酉戌亥子丑'[ordinal];
  return {'年柱': year, '月建': month};
}

Iterable<List<String>> _ephemeris(String name) =>
    File('test/fixtures/$name.txt')
        .readAsLinesSync()
        .where((line) => line.isNotEmpty && !line.startsWith('#'))
        .map((line) => line.split(' '));

void _checkTransition(
  DateTime event, {
  required int seconds,
  bool changes = true,
}) {
  for (final offset in [-seconds, seconds]) {
    final stamp = event.add(Duration(seconds: offset)).toIso8601String();
    final turn = event.month - (changes && offset < 0 ? 1 : 0);
    final actual = calendarAt(stamp);
    expect(
      {'年柱': actual['年柱'], '月建': actual['月建']},
      _yearMonth(event.year, turn),
      reason: stamp,
    );
  }
}

void main() {
  test('4096 组合逐位核纳甲、缺亲飞伏、回头和以本宫定变爻六亲', () {
    const trigrams = ['坤', '震', '坎', '兑', '艮', '离', '巽', '乾'];
    String pair(int mask) => trigrams[mask ~/ 8] + trigrams[mask % 8];
    var transforms = 0, hiddenCount = 0;
    for (var base = 0; base < 64; base++) {
      final signs = pair(base);
      final staticChart = buildChart(
        List.generate(6, (i) => base & (1 << i) == 0 ? 8 : 7),
      );
      final palace = staticChart['卦宫'] as String;
      final visible = List.generate(6, (i) => _line(signs, i, palace[2]));
      final relatives = visible.map((r) => r['六亲']).toSet();
      final hidden = List.generate(6, (i) {
        final precedent = _line(palace[0] * 2, i, palace[2]);
        if (relatives.contains(precedent['六亲'])) return null;
        hiddenCount++;
        return precedent;
      });
      for (var next = 0; next < 64; next++) {
        final values = List.generate(6, (i) {
          final bit = 1 << i;
          return base & bit == 0
              ? (next & bit == 0 ? 8 : 6)
              : (next & bit == 0 ? 9 : 7);
        });
        final chart = buildChart(values);
        final rows = _rows(chart);
        for (var i = 0; i < 6; i++) {
          final row = rows[i];
          for (final e in visible[i].entries) {
            if (row[e.key] != e.value) {
              fail(
                '$values 第${i + 1}爻 ${e.key} 应为 ${e.value}，实为 ${row[e.key]}',
              );
            }
          }
          expect(row['伏神'], hidden[i], reason: '$signs 第${i + 1}爻');
          if (values[i] == 6 || values[i] == 9) {
            transforms++;
            expect(
              row['变爻'],
              _line(pair(next), i, palace[2], visible[i]['五行']),
              reason: '$values 第${i + 1}爻',
            );
          } else {
            expect(row.containsKey('变爻'), isFalse);
          }
        }
      }
    }
    expect(transforms, 12288);
    expect(hiddenCount, 56);
  });

  test('六十日与十二月交叉核对本变伏的旬空、日冲、月破及下一值日', () {
    const voidPairs = ['戌亥', '申酉', '午未', '辰巳', '寅卯', '子丑'];
    const spirits = ['青龙', '朱雀', '勾陈', '腾蛇', '白虎', '玄武'];
    const first = ['青龙', '青龙', '朱雀', '朱雀', '勾陈', '腾蛇', '白虎', '白虎', '玄武', '玄武'];
    const opposite = '午未申酉戌亥子丑寅卯辰巳';
    for (var i = 0; i < 60; i++) {
      final day = _pillar(i);
      final empty = voidPairs[i ~/ 10];
      for (var m = 0; m < 12; m++) {
        final month = _branches[m];
        for (final values in const [
          [9, 9, 9, 9, 9, 9],
          [6, 6, 6, 6, 6, 6],
          [9, 6, 9, 8, 7, 6],
        ]) {
          final chart = buildChart(
            values,
            historicalMonth: month,
            historicalDay: day,
          );
          expect(chart['旬空'], empty.split(''));
          expect(chart['月破'], opposite[m]);
          for (final row in _rows(chart)) {
            final pos = (row['爻位'] as int) - 1;
            expect(
              row['六神'],
              spirits[(spirits.indexOf(first[i % 10]) + pos) % 6],
            );
            expect(row['月破'], row['地支'] == opposite[m]);
            for (final kind in ['本爻', '变爻', '伏神']) {
              final line = kind == '本爻' ? row : row[kind];
              if (line is! Map) continue;
              final facts = row['$kind月日'] as Map;
              final branch = line['地支'] as String;
              final isVoid = empty.contains(branch);
              final clashes = opposite[i % 12] == branch;
              final element = _element(month);
              expect(facts['旬空'], isVoid);
              expect((facts['日辰'] as String).contains('六冲'), clashes);
              expect(
                (facts['月令'] as String).contains('六冲'),
                branch == opposite[m],
              );
              final support =
                  element == line['五行'] || _generates[element] == line['五行'];
              expect(
                facts.containsKey('日冲提要'),
                kind == '本爻' &&
                    clashes &&
                    isVoid &&
                    support &&
                    branch != opposite[m],
              );
              final next = List.generate(12, (delta) => _pillar(i + 1 + delta));
              expect(
                facts['下次值日'],
                isVoid ? next.singleWhere((d) => d.endsWith(branch)) : null,
              );
              if (line['回头'] == '克') {
                final hit = opposite[_branches.indexOf(branch)];
                expect(
                  facts['下次冲变支日'],
                  next.singleWhere((d) => d.endsWith(hit)),
                );
              } else {
                expect(facts.containsKey('下次冲变支日'), isFalse);
              }
            }
          }
        }
      }
    }
  });

  test('五个年份十二节前后一分钟，跨时区换月换年与当地民用日', () {
    final points = File('test/fixtures/十二节UTC.txt')
        .readAsLinesSync()
        .where((s) => s.isNotEmpty && !s.startsWith('#'))
        .map(DateTime.parse)
        .toList();
    expect(points, hasLength(60));
    expect(points.map((p) => p.year).toSet(), {1900, 2000, 2024, 2026, 2099});
    for (final (i, instant) in points.indexed) {
      expect(instant.month, i % 12 + 1);
      for (final delta in [-60, 60]) {
        final day = instant.add(Duration(seconds: delta));
        final turn = instant.month - (delta < 0 ? 1 : 0);
        for (final (minutes, zone) in [
          (-300, '-05:00'),
          (0, 'Z'),
          (480, '+08:00'),
          (345, '+05:45'),
        ]) {
          final local = day.add(Duration(minutes: minutes));
          final input = local.toIso8601String().replaceFirst('Z', zone);
          final date = DateTime.utc(local.year, local.month, local.day);
          final expectedDay = _pillar(
            date.difference(DateTime.utc(2000, 1, 7)).inDays,
          );
          expect(calendarAt(input), {
            ..._yearMonth(instant.year, turn),
            '日辰': expectedDay,
          }, reason: input);
        }
      }
    }
  });

  test('香港天文台 2026–2028 年全部 72 个节气，节换月、中气不换月', () {
    // HKO publishes to the minute. Allow for rounding plus the few seconds
    // between ephemerides, without asserting a particular second from HKO.
    final years = _ephemeris('HKO节气').toList();
    expect(years.map((r) => r.first), ['2026', '2027', '2028']);
    for (final row in years) {
      expect(row, hasLength(25));
      for (var i = 0; i < 24; i++) {
        final event = DateTime.parse('${row.first}-${row[i + 1]}+08:00');
        expect(event.month, i ~/ 2 + 1);
        _checkTransition(event, seconds: 32, changes: i.isEven);
      }
    }
  });

  test('独立 DE440s 太阳视黄经对照，1900–2100 年全部 2412 个节的两侧', () {
    final years = _ephemeris('DE440s十二节UT1').toList();
    expect(years, hasLength(201));
    for (final (index, row) in years.indexed) {
      expect(row, hasLength(13));
      final year = 1900 + index;
      expect(row.first, '$year');
      for (var m = 1; m <= 12; m++) {
        final month = m.toString().padLeft(2, '0');
        final event = DateTime.parse('$year-$month-${row[m]}Z');
        // UTC fields are a comparison axis for UT1. Long-range estimates of
        // Earth rotation (ΔT) diverge, especially beyond 2050. Do not imply
        // that a future UTC transition is already known to the second.
        _checkTransition(event, seconds: year < 2050 ? 5 : 120);
      }
    }
  });

  test('天文台日干支锚点、闰日和 73414 个民用日逐日连续', () {
    // Hong Kong Observatory monthly calendars, Gregorian day column.
    // https://www.hko.gov.hk/tc/gts/astron2024/files/HKO_almanac_2024.pdf#page=7
    // https://www.hko.gov.hk/tc/gts/astron2026/files/2026cal02.pdf
    // https://www.hko.gov.hk/tc/gts/astron2026/files/2026cal12.pdf
    for (final (date, expected) in const [
      ('2024-02-29', '癸亥'),
      ('2026-02-03', '戊申'),
      ('2026-02-04', '己酉'),
      ('2026-02-05', '庚戌'),
      ('2026-12-13', '辛酉'),
    ]) {
      expect(calendarAt('${date}T00:00:00+08:00')['日辰'], expected);
      expect(calendarAt('${date}T23:59:59.999999+08:00')['日辰'], expected);
    }
    final anchor = DateTime.utc(
      2026,
      2,
      4,
    ); // 己酉 is entry 45 counting from zero.
    final start = DateTime.utc(1900);
    final count = DateTime.utc(2101).difference(start).inDays;
    expect(count, 73414);
    for (var delta = 0; delta < count; delta++) {
      final day = start.add(Duration(days: delta));
      final expected = _pillar(45 + day.difference(anchor).inDays);
      final actual = calendarAt(day.toIso8601String())['日辰'];
      if (actual != expected) {
        fail('$day 日辰应为 $expected，得到 $actual');
      }
    }
  });

  test('2026 立春同一秒前后，年、月跟随绝对时刻，日辰只随原时区零点', () {
    // The 20:02:08 UT crossing is independently resolved in the DE440s table.
    for (final (date, clock, zone, day) in const [
      ('2026-02-03', '08:02', '-12:00', '戊申'),
      ('2026-02-03', '20:02', 'Z', '戊申'),
      ('2026-02-04', '01:47', '+05:45', '己酉'),
      ('2026-02-04', '04:02', '+08:00', '己酉'),
      ('2026-02-04', '10:02', '+14:00', '己酉'),
    ]) {
      expect(calendarAt('${date}T$clock:07.999999$zone'), {
        '年柱': '乙巳',
        '月建': '己丑',
        '日辰': day,
      });
      expect(calendarAt('${date}T$clock:08$zone'), {
        '年柱': '丙午',
        '月建': '庚寅',
        '日辰': day,
      });
    }
  });

  test('补充古例含未成、得见、未载应验和月日残缺', () {
    final book =
        jsonDecode(File('test/fixtures/补充对照.json').readAsStringSync()) as Map;
    Map<String, Object?> chartFor(Map item) => verifyChartInput({
      for (final key in [
        'question',
        'values',
        'historicalMonth',
        'historicalDay',
      ])
        key: item[key],
    });
    final cases = (book['cases'] as List).cast<Map>();
    expect(cases, hasLength(5));
    final charts = <String, Map<String, Object?>>{};
    for (final item in cases) {
      final chart = chartFor(item);
      charts[item['id'] as String] = chart;
      final ref = item['reference'] as Map;
      expect(
        [
          chart['本卦'],
          chart['之卦'],
          chart['世爻'],
          chart['应爻'],
          [
            for (final row in _rows(chart))
              if (row['动'] == true) row['爻位'],
          ],
        ],
        [
          ref['primary'],
          ref['changed'],
          ref['hostLine'],
          ref['guestLine'],
          ref['movingLines'],
        ],
        reason: item['id'] as String,
      );
      expect(chart.containsKey('reference'), isFalse);
    }
    final xu = _rows(charts['ZS14-xu']!);
    expect(xu[1]['六亲'], '官鬼');
    expect(xu[1]['地支'], '寅');
    expect(xu[3]['六亲'], '子孙');
    final kui = _rows(charts['ZS15-kui-sun']!);
    expect(kui[4]['地支'], '未');
    expect(kui[4]['伏神'], containsPair('地支', '子'));
    expect(kui[4]['伏神月日'], containsPair('旬空', true));
    final meeting = _rows(charts['ZS16-tongren']!)[2];
    expect(meeting['地支'], '亥');
    expect(meeting['本爻月日'], containsPair('下次值日', '乙亥'));
    final jiji = charts['ZS17-jiji-huan']!;
    expect(_rows(jiji)[2]['月破'], isTrue);
    expect(_rows(jiji)[2]['变爻'], containsPair('地支', '午'));
    expect(_rows(jiji).last['旬空'], isTrue);
    expect((jiji['次日起十二日干支'] as List).first, '戊午');
    final ge = _rows(charts['ZS18-ge']!);
    expect(ge[2]['伏神'], containsPair('地支', '午'));
    expect(ge[3]['六亲'], '兄弟');
    final partial = chartFor((book['ambiguityCases'] as List).single);
    expect(partial['本卦'], '地雷复');
    expect(partial['旬空'], ['辰', '巳']);
    expect(partial['月破'], isNull);
    expect(_rows(partial)[1]['伏神'], containsPair('干支', '乙巳'));
    expect(_rows(partial)[1]['伏神月日'], isNot(contains('月令')));
  });
}
