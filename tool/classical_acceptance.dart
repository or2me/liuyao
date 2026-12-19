import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/reading.dart';
import 'package:liuyao_chart/liuyao_chart.dart';

class _Network extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = Platform.environment['READING_API_KEY'];

  test(
    '用古例原问和原盘向手机在线接口盲测',
    () async {
      final config = ReadingConfig(
        Platform.environment['READING_ENDPOINT']!,
        Platform.environment['READING_MODEL']!,
        key!,
      );
      final fixtureFile = File('test/fixtures/增删卜易盲测.json');
      final fixture = jsonDecode(await fixtureFile.readAsString()) as Map;
      final cases = (fixture['cases'] as List).cast<Map>();
      expect(cases.length, greaterThanOrEqualTo(12));
      final reports = <Map>[];
      final output = File('build/acceptance/古例在线回复.json');
      await output.parent.create(recursive: true);

      Future<Map> readCase(Map example) async {
        final chart = buildChart(
          (example['values'] as List).cast<int>(),
          question: example['question'] as String,
          historicalMonth: example['historicalMonth'] as String?,
          historicalDay: example['historicalDay'] as String?,
        );
        final reference = example['reference'] as Map;
        final moving = (chart['六爻'] as List).cast<Map>().where(
          (row) => row['动'] == true,
        );
        expect(chart['本卦'], reference['primary'], reason: example['id']);
        expect(chart['之卦'], reference['changed'], reason: example['id']);
        expect(chart['世爻'], reference['hostLine'], reason: example['id']);
        expect(chart['应爻'], reference['guestLine'], reason: example['id']);
        expect(
          moving.map((row) => row['爻位']),
          reference['movingLines'],
          reason: example['id'],
        );
        final report = <String, Object?>{
          'id': example['id'],
          '本卦': chart['本卦'],
          '之卦': chart['之卦'],
        };
        try {
          final reading = await requestReading(config, chart);
          report.addAll({
            '占辞': reading.verdict,
            '断据': reading.details,
            '应期': reading.timing,
          });
        } on FormatException catch (error) {
          report['错误'] = error.message;
        } catch (error) {
          report['错误'] = error.runtimeType.toString();
        }
        return report;
      }

      await HttpOverrides.runZoned(() async {
        for (var first = 0; first < cases.length; first += 3) {
          reports.addAll(
            await Future.wait(cases.skip(first).take(3).map(readCase)),
          );
          await output.writeAsString(
            const JsonEncoder.withIndent('  ').convert(reports),
          );
        }
      }, createHttpClient: (context) => _Network().createHttpClient(context));
      expect(reports.where((report) => report.containsKey('错误')), isEmpty);
    },
    skip:
        key == null ||
            key.isEmpty ||
            !Platform.environment.containsKey('READING_ENDPOINT') ||
            !Platform.environment.containsKey('READING_MODEL')
        ? '需设置 READING_API_KEY、READING_ENDPOINT、READING_MODEL'
        : false,
    timeout: const Timeout(Duration(minutes: 12)),
  );
}
