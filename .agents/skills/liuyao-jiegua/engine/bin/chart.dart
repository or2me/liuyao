import 'dart:convert';
import 'dart:io';

import 'package:liuyao_chart/chart_input.dart';

Future<void> main(List<String> args) async {
  try {
    if (args.length != 1)
      throw const FormatException(
        '用法：dart run bin/chart.dart <UTF-8 JSON 文件或 ->',
      );
    final source = args.single == '-'
        ? await stdin.transform(utf8.decoder).join()
        : await File(args.single).readAsString();
    final chart = verifyChartInput(jsonDecode(source));
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(chart));
  } on FormatException catch (error) {
    stderr.writeln(error.source == null ? error.message : '输入不是有效的 UTF-8 JSON');
    exitCode = 65;
  } catch (error) {
    stderr.writeln(error);
    exitCode = 65;
  }
}
