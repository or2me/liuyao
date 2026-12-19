import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/reading.dart';
import 'package:liuyao_chart/liuyao_chart.dart';

// Load only the question, cast and recorded calendar. No answer, tags,
// chapter title or generated acceptance report reaches the reader.
Map<String, Map<String, Object?>> _cases() {
  final result = <String, Map<String, Object?>>{};
  for (final file in ['增删卜易盲测', '补充对照']) {
    final book =
        jsonDecode(File('test/fixtures/$file.json').readAsStringSync()) as Map;
    for (final item in [
      ...book['cases'] as List,
      ...book['ambiguityCases'] as List,
    ]) {
      if (item['values'] == null) continue;
      result[item['id'] as String] = buildChart(
        (item['values'] as List).cast<int>(),
        question: item['question'] as String,
        historicalMonth: item['historicalMonth'] as String?,
        historicalDay: item['historicalDay'] as String?,
      );
    }
  }
  return result;
}

void _noWindow(LocalReading reading, String reason) {
  expect(reading.timing, isNull, reason: reason);
  expect(reading.timingReason, isNull, reason: reason);
}

void main() {
  final cases = _cases();
  LocalReading read(String id, [String? question]) =>
      LocalReading.fromChart({...cases[id]!, '占事': ?question});

  for (final (id, position, role, day) in const [
    ('ZS06-qian-guai', 6, '父母', '乙未'),
    ('ZS09-bi-document', 2, '父母', '甲午'),
    ('ZS10-heng-daguo', 2, '父母', null),
    ('ZS11-shike-bi', 5, '世', '庚午'),
    ('ZS12-yi', 3, '妻财', '戊戌'),
  ]) {
    test('本机读盘 $id 取第 $position 爻，${day ?? '不定日'}', () {
      final reading = read(id);
      expect(reading.position, position);
      expect(reading.reason, contains(role));
      if (day == null) {
        _noWindow(reading, id);
      } else {
        expect(reading.timing, contains(day));
        expect(reading.timingReason, isNotEmpty);
      }
      switch (id) {
        case 'ZS06-qian-guai':
          expect(reading.timing, contains('变爻'));
          expect(reading.reason, contains('月破'));
        case 'ZS09-bi-document':
          expect(reading.timing, allOf(contains('二爻'), contains('伏神')));
          expect(reading.reason, contains('伏神'));
        case 'ZS10-heng-daguo':
          expect(reading.headline, contains('考试'));
          expect(reading.reason, contains('二爻父母'));
          expect(reading.reason, isNot(contains('伏兄弟')));
        case 'ZS11-shike-bi':
          // Focus remains the host while the date is derived from line six.
          expect(reading.timing, contains('上爻'));
          expect(
            reading.timingReason,
            allOf(contains('午日'), contains('冲'), contains('合')),
          );
        case 'ZS12-yi':
          expect(reading.timing, contains('本日'));
          expect(reading.timing, isNot(contains('甲辰')));
          expect(reading.reason, contains('持世'));
      }
    });
  }

  test('负例与正例分开，飞神克伏、世克官不因出空就断成', () {
    for (final (id, pos, blocker) in const [
      ('ZS14-xu', 2, '世爻克用'),
      ('ZS15-kui-sun', 5, '飞神克'),
      ('ZS18-ge', 3, '飞神克'),
    ]) {
      final result = read(id);
      expect(result.position, pos, reason: id);
      expect(result.reason, contains(blocker), reason: id);
      _noWindow(result, id);
    }
    // Explicitly asking when does not override the restraint.
    _noWindow(read('ZS15-kui-sun', '所求之财何日能得到？'), '伏财受制');
    final supported = read('ZS16-tongren');
    expect(supported.position, 3);
    expect(supported.timing, contains('乙亥'));
  });

  test('按口语辨收款，兼看克伏和同位动化，不从隐伏关系推断到账日', () {
    for (final question in [null, '那笔钱明天能拿到吗？', '我这笔钱还能要回吗？']) {
      final result = read('ZS17-jiji-huan', question);
      expect(result.position, 3);
      expect(result.reason, contains('飞神克伏'));
      expect(result.reason, contains('化出与伏神同支的妻财'));
      _noWindow(result, '不能按飞神或伏神直接定日');
    }
    expect(read('ZS17-jiji-huan', '这笔钱应该怎么花？').position, isNull);
  });

  test('口语问赚到或挣到的钱款，兼容空格、中文金额和短问', () {
    for (final question in [
      '我 8 月能赚到 3.5 万吗？',
      '这周能挣到两千块钱吗',
      '能赚到钱吗？',
      '今年挣够 8,500 元',
      '本月赚钱吗',
    ]) {
      final result = read('ZS12-yi', question);
      expect(result.position, 3, reason: question);
      expect(result.reason, contains('妻财'), reason: question);
      expect(questionHint(question), isNull, reason: question);
    }
    for (final question in [
      '三万元的车值得买吗？',
      '能赚到两万粉丝吗？',
      '能挣到五个积分吗？',
      '能赚到一块金牌吗？',
      '替朋友问能不能赚到三千元？',
      '能赚到钱还是找到工作？',
      '投资股票能赚到钱吗？',
    ]) {
      expect(read('ZS12-yi', question).position, isNull, reason: question);
    }
  });

  test('提问引导只提醒明显缺少对象、事项或混问的情况', () {
    for (final question in ['文书能否办成', '明天能回款吗', '能否得见，若得须待何时？']) {
      expect(questionHint(question), isNull, reason: question);
    }
    expect(questionHint('什么时候回来？'), contains('谁'));
    expect(questionHint('这件事能成吗？'), contains('结果'));
    expect(questionHint('能找到工作吗？感情如何？'), contains('一件'));
    expect(hasQuestionText('这件事能成吗？'), isTrue);
    expect(hasQuestionText('  ！？… '), isFalse);
    expect(hasQuestionText('   '), isFalse);
  });

  test('同盘更换问法，不夹带原题应期，不在问题给定时限以外挑日子', () {
    for (final question in [
      '所候公文能否领到？',
      '所候公文今天能领到吗？',
      '所候公文明天能领到吗？',
      '公文一日内能领到吗？',
      '下月何日可以领到公文？',
      '今年何时可以领到公文？',
      '本月能否领到公文？', // 无公历起卦日，无法证明候日仍在同月。
    ]) {
      final answer = read('ZS09-bi-document', question);
      expect(answer.position, 2, reason: question);
      _noWindow(answer, question);
    }
    for (final limit in ['后天', '两天内', '2日内']) {
      expect(read('ZS09-bi-document', '公文$limit能领到吗？').timing, contains('甲午'));
    }
    final tomorrow = read('ZS12-yi', '明日能收到这笔回款吗？');
    _noWindow(tomorrow, '不将当日冲空延到明日');
    expect(tomorrow.headline, isNot(contains('当天')));
  });

  test('缺月缺日、代问、语义冲突、多处静爻不强选用神', () {
    for (final id in ['AMB02-undated-dun', 'AMB04-fu-document']) {
      final result = read(id);
      expect(result.position, isNull);
      expect(result.headline, contains('月日'));
      _noWindow(result, id);
    }
    for (final question in ['', '替弟弟问公文何时领到？', '何时能拿到公文或者回款？', '不是问公文何日领到']) {
      final result = read('ZS09-bi-document', question);
      expect(result.position, isNull, reason: question);
      _noWindow(result, question);
    }
    final unclear = LocalReading.fromChart(
      buildChart(
        List.filled(6, 7),
        question: '公文何时能领到？',
        historicalMonth: '卯',
        historicalDay: '壬辰',
      ),
    );
    expect(unclear.position, isNull);
    expect(unclear.headline, contains('多处'));
    _noWindow(unclear, '乾卦两处父母静爻');
  });

  test('高风险问题即使含明确动爻、明确时间和常规关键词，也只列传统取法', () {
    for (final result in [
      for (final id in [
        'ZS05-kun-heng',
        'ZS08-li-kan',
        'ZS13-dun-lawsuit',
        'AMB03-subject',
      ])
        read(id),
      for (final q in [
        '股票投资近日能回款吗？',
        '治疗后父亲哪日可能归家？',
        '失踪的父亲何日回家？',
        '法院判决的公文何时送达？',
      ])
        read('ZS06-qian-guai', q),
    ]) {
      expect(result.position, isNull);
      expect(result.headline, contains('取法'));
      _noWindow(result, result.headline);
    }
  });

  test('同一瞬间按起卦地零点区分明日，按当地周末限制本周候日', () {
    LocalReading at(String stamp, String horizon) => LocalReading.fromChart(
      buildChart(
        [7, 8, 7, 8, 8, 7],
        timestamp: stamp,
        question: '公文$horizon可以领到吗？',
      ),
    );
    const west = '2024-03-30T23:30:00-05:00';
    const east = '2024-03-31T10:15:00+05:45';
    expect(DateTime.parse(west), DateTime.parse(east));
    expect(at(west, '明日').timing, contains('甲午'));
    _noWindow(at(east, '明日'), '同一瞬间东侧已是甲午日');
    const saturday = '2025-03-22T23:30:00-05:00';
    _noWindow(at(saturday, '本周'), '下周三不能放进本周');
    expect(at(saturday, '本月').timing, contains('甲午'));
  });

  test('4096 组本变卦轮换九类问题，取用位置和候日都有原盘依据', () {
    const questions = [
      ('回款何时到账？', '妻财'),
      ('何时能领到公文？', '父母'),
      ('考试何时能通过？', '父母'),
      ('何时可以入职？', '官鬼'),
      ('何时谒见贵人？', '官鬼'),
      ('父亲何日归家？', '父母'),
      ('求婚何时有结果？', '世应'),
      ('合作何时能谈成？', '兄弟'),
      ('近日竞争如何？', '兄弟'),
    ];
    var withWindow = 0, withPosition = 0;
    for (var i = 0; i < 4096; i++) {
      final (question, role) = questions[i % questions.length];
      final values = List.generate(6, (n) => 6 + ((i >> (2 * n)) & 3));
      final chart = buildChart(
        values,
        historicalMonth: branches[(i ~/ 60) % 12],
        historicalDay: stems[i % 10] + branches[i % 12],
        question: question,
      );
      final rows = (chart['六爻'] as List).cast<Map>();
      final answer = LocalReading.fromChart(chart);
      final label = '$question $values';
      expect(answer.headline, isNotEmpty, reason: label);
      expect(answer.reason, isNotEmpty, reason: label);
      expect(answer.timing != null, answer.timingReason != null, reason: label);
      if (answer.position case final int pos) {
        withPosition++;
        expect(pos, inInclusiveRange(1, 6), reason: label);
        final row = rows[pos - 1];
        if (role == '世应') {
          expect(row['世应'], isNotNull, reason: label);
        } else {
          expect(
            [row['六亲'], (row['伏神'] as Map?)?['六亲']],
            contains(role),
            reason: label,
          );
        }
      }
      if (answer.timing case final String timing) {
        withWindow++;
        expect(answer.position, isNotNull, reason: label);
        final days = <String>{};
        for (final row in rows) {
          for (final layer in ['本爻月日', '变爻月日', '伏神月日']) {
            if (row[layer] case final Map facts) {
              if (facts['日冲提要'] != null) days.add(chart['日辰'] as String);
              for (final key in ['下次值日', '下次冲变支日']) {
                if (facts[key] case final String day) days.add(day);
              }
            }
          }
        }
        expect(days.any(timing.contains), isTrue, reason: '$label $timing');
      }
    }
    expect(withPosition, greaterThan(0));
    expect(withWindow, inInclusiveRange(1, 4095));
  });
}
