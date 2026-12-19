// Reproduce public examples locally. Only the four input fields go into the
// engine. No session, model endpoint, credentials or network are used.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/reading.dart';
import 'package:liuyao_chart/liuyao_chart.dart';

void main() {
  test('公开案例离线回放与排盘交叉核对', () {
    final report = <Map<String, Object?>>[];
    for (final book in ['增删卜易盲测', '补充对照']) {
      final data = jsonDecode(
        File('test/fixtures/$book.json').readAsStringSync(),
      ) as Map;
      for (final sample in [
        ...data['cases'] as List,
        ...data['ambiguityCases'] as List,
      ]) {
        if (sample['values'] == null) continue;
        final chart = buildChart(
          (sample['values'] as List).cast<int>(),
          question: sample['question'] as String,
          historicalDay: sample['historicalDay'] as String?,
          historicalMonth: sample['historicalMonth'] as String?,
        );
        final local = LocalReading.fromChart(chart);
        final expected = sample['reference'] as Map?;
        final changes = [
          for (final r in chart['六爻'] as List)
            if (r['动'] == true) r['爻位'],
        ];
        if (expected != null) {
          for (final (value, key) in [
            (chart['本卦'], 'primary'),
            (chart['之卦'], 'changed'),
            (chart['世爻'], 'hostLine'),
            (chart['应爻'], 'guestLine'),
            (changes, 'movingLines'),
          ]) {
            expect(value, expected[key], reason: '${sample['id']} $key');
          }
        }
        report.add({
          '编号': sample['id'],
          '占事': chart['占事'],
          '本卦': chart['本卦'],
          '之卦': chart['之卦'],
          '动爻': changes,
          '世爻': chart['世爻'],
          '应爻': chart['应爻'],
          '初读': local.headline,
          '依据': local.reason,
          '应期': local.timing,
          '应期说明': local.timingReason,
          '书载': expected?['outcome'],
          '来源': sample['source']?['url'],
        });
      }
    }
    final base = Directory.current.path.contains('host-tests-')
        ? '..'
        : 'build';
    final dir = Directory('$base/acceptance')..createSync(recursive: true);
    File('${dir.path}/offline.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(report));
    expect(report.length, greaterThanOrEqualTo(21));
  });
}
