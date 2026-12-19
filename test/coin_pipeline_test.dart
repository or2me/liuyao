import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/casting.dart' show CastResult;
import 'package:liuyao_chart/chart_input.dart';
import 'package:liuyao_chart/liuyao_chart.dart';

const _stamp = '2026-12-08T10:00:47.123456+05:45';
const _methods = ['手动', '手动', '自动', '自动', '自动', '自动'];

void _checkRecord(
  List<int> values,
  List<List<String>> coins,
  List<String> methods,
  int base,
  int moving,
  int flip,
) {
  final chart = buildChart(
    values,
    question: '何时收到回信？',
    timestamp: _stamp,
    coins: coins,
    methods: methods,
  );
  final next = moving == 0 ? null : base ^ moving;
  expect(chart['本卦码'], base, reason: '$values');
  expect(chart['之卦码'], next, reason: '$values');
  expect(chart['本卦'], hexagramName(values));
  expect(
    chart['之卦'],
    next == null ? null : hexagramName(values, changed: true),
  );
  expect(chart['起卦时刻'], _stamp);

  final record = jsonDecode(jsonEncode(chart)) as Map<String, dynamic>;
  final rows = (record['六爻'] as List).cast<Map>();
  for (var i = 0; i < 6; i++) {
    final row = rows[i];
    final changes = moving & (1 << i) != 0;
    if (row['爻位'] != i + 1 ||
        row['爻值'] != values[i] ||
        row['爻象'] != const ['老阴', '少阳', '少阴', '老阳'][values[i] - 6] ||
        row['动'] != changes ||
        row.containsKey('变爻') != changes ||
        row['方式'] != _methods[i] ||
        !listEquals(row['钱面'] as List, coins[i])) {
      fail('$values 的第${i + 1}爻与原始钱面 ${coins[i]} 不符，实际为 $row');
    }
  }
  expect(verifyChartInput(record), chart, reason: '$values');

  // Flip one of the 18 recorded faces, keeping the claimed line value.
  final faces = rows[flip ~/ 3]['钱面'] as List;
  faces[flip % 3] = faces[flip % 3] == '背' ? '字' : '背';
  expect(
    () => verifyChartInput(record),
    throwsFormatException,
    reason: '$values 第${flip ~/ 3 + 1}掷的第${flip % 3 + 1}枚已被翻面',
  );
}

void _checkAllCasts() {
  final patterns = [
    for (var bits = 0; bits < 8; bits++)
      List<bool>.unmodifiable([
        for (var n = 0; n < 3; n++) bits & (1 << n) != 0,
      ]),
  ];
  final values = List<int>.filled(6, 0);
  final faces = List<List<String>>.filled(6, const []);
  final methods = List<String>.filled(6, '');
  final counts = List<int>.filled(4096, 0);
  final movingCounts = List<int>.filled(7, 0);
  var records = 0;

  // Each successive three bits represent a single throw, bottom line first.
  for (var draw = 0; draw < (1 << 18); draw++) {
    var base = 0, moving = 0, changes = 0, group = 0;
    for (var i = 0; i < 6; i++) {
      final backs = patterns[(draw >> (3 * i)) & 7];
      final score = backs.fold<int>(0, (sum, back) => sum + (back ? 3 : 2));
      final cast = CastResult(id: i + 1, coins: backs, automatic: i >= 2);
      faces[i] = [for (final back in cast.coins) back ? '背' : '字'];
      methods[i] = cast.automatic ? '自动' : '手动';
      values[i] = cast.value;
      final fromFaces = coinValue(faces[i]);
      if (!listEquals(backs, cast.coins) ||
          cast.value != score ||
          fromFaces != score) {
        fail(
          '组合 $draw 第${i + 1}掷 $backs 应为 $score，实得 ${cast.value}、$fromFaces',
        );
      }
      group = group * 4 + (score - 6);
      if (score == 7 || score == 9) base |= 1 << i;
      if (backs[0] == backs[1] && backs[1] == backs[2]) {
        moving |= 1 << i;
        changes++;
      }
    }
    final original = hexagramMask(values);
    final changed = hexagramMask(values, changed: true);
    if (original != base || changed != (base ^ moving)) {
      fail(
        '组合 $draw $values 卦码应为 $base → ${base ^ moving}，实为 $original → $changed',
      );
    }
    movingCounts[changes]++;
    // Equal scores differ only in the ordering of the coins within a throw.
    if (counts[group]++ == 0) {
      _checkRecord(values, faces, methods, base, moving, group % 18);
      records++;
    }
  }
  expect(records, 4096);
  for (var group = 0; group < counts.length; group++) {
    var expected = 1;
    for (var n = 0; n < 6; n++) {
      expected *= const [1, 3, 3, 1][(group >> (2 * n)) & 3];
    }
    expect(counts[group], expected, reason: '六爻值组 ${group.toRadixString(4)}');
  }
  // Coefficients of (6 + 2x)^6, with x marking one moving line.
  expect(movingCounts, [46656, 93312, 77760, 34560, 8640, 1152, 64]);
}

void main() {
  test('离线穷举 262144 组六掷钱面，核对 4096 组爻值的本变卦、分布和卦案往返', () {
    final clock = Stopwatch()..start();
    var clients = 0;
    HttpOverrides.runZoned(
      _checkAllCasts,
      createHttpClient: (_) {
        clients++;
        throw StateError('投掷、排盘和复算应在本地完成');
      },
    );
    clock.stop();
    expect(clients, 0);
    debugPrint('钱面穷举与卦案复算用时 ${clock.elapsedMilliseconds} ms');
  });
}
