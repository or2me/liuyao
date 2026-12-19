import 'liuyao_chart.dart';

/// Rebuild a chart from a decoded JSON request or the phone's copied chart.
/// Treat all supplied chart facts as claims, never as calculation inputs.
Map<String, Object?> verifyChartInput(Object? source) {
  if (source is! Map<String, Object?>) {
    throw const FormatException('请输入含爻值、钱面或手机卦案的 JSON 对象');
  }
  String? stringField(String key, [String? alias]) {
    if (alias != null &&
        source.containsKey(key) &&
        source.containsKey(alias) &&
        source[key] != source[alias]) {
      throw FormatException('两处$key不一致');
    }
    final value = source[key] ?? (alias == null ? null : source[alias]);
    if (value == null) return null;
    if (value is! String) throw FormatException('$key须为文字');
    return value;
  }

  final records = source.containsKey('六爻') ? _records(source['六爻']) : null;
  List<Object?>? field(String key) {
    if (records == null || !records.first.containsKey(key)) return null;
    return [for (final row in records) row[key]];
  }

  final rawValues = source['values'] ?? field('爻值');
  final rawCoins = source['coins'] ?? field('钱面');
  if (rawValues == null && rawCoins == null) {
    throw const FormatException('需要六个爻值或六组三钱');
  }
  final coins = rawCoins == null ? null : _coins(rawCoins);
  final values = rawValues == null
      ? coins!.map(coinValue).toList()
      : _values(rawValues);
  final methods = field('方式');
  if (methods != null && methods.any((e) => e is! String || e.trim().isEmpty)) {
    throw const FormatException('每爻的投掷方式须为非空文字');
  }
  final timestamp = stringField('起卦时刻', 'timestamp');
  final chart = buildChart(
    values,
    question: stringField('占事', 'question') ?? '',
    timestamp: timestamp,
    coins: coins,
    methods: methods?.cast<String>(),
    historicalMonth: timestamp == null
        ? stringField('月建', 'historicalMonth')
        : stringField('historicalMonth'),
    historicalDay: timestamp == null
        ? stringField('日辰', 'historicalDay')
        : stringField('historicalDay'),
  );
  for (final key in {...chart.keys, '历法', '次日起十二日干支', '动变三合候选'}) {
    if (key == '六爻' || key == '占事') continue;
    if (source.containsKey(key) && !_same(source[key], chart[key])) {
      throw FormatException('原卦案的$key与复算不符');
    }
  }
  if (records != null) {
    final verified = chart['六爻'] as List<Map<String, Object?>>;
    for (var i = 0; i < records.length; i++) {
      final row = verified[i];
      for (final entry in records[i].entries) {
        if (row.containsKey(entry.key) && _same(entry.value, row[entry.key])) {
          continue;
        }
        if (source['版本'] == 1 &&
            entry.key == '本爻月日' &&
            _legacyMonthHint(entry.value, row)) {
          continue;
        }
        throw FormatException('原卦案第${i + 1}爻的${entry.key}与复算不符');
      }
    }
  }
  return chart;
}

List<Map<String, Object?>> _records(Object? input) {
  if (input is! List || input.length != 6) {
    throw const FormatException('手机卦案须按初爻至上爻录入六条记录');
  }
  final rows = <Map<String, Object?>>[];
  for (final item in input) {
    if (item is! Map<String, Object?> ||
        item['爻位'] is! int ||
        item['爻位'] != rows.length + 1) {
      throw const FormatException('手机卦案须按初爻至上爻录入六条记录');
    }
    rows.add(item);
  }
  for (final key in ['爻值', '钱面', '方式']) {
    if (rows.any((row) => row.containsKey(key)) &&
        rows.any((row) => row[key] == null)) {
      throw FormatException('六条记录的$key须完整');
    }
  }
  return rows;
}

List<int> _values(Object input) {
  if (input is! List || input.length != 6) {
    throw const FormatException('须按初爻至上爻录入六个爻值');
  }
  final values = <int>[];
  for (final value in input) {
    if (value is! int || value < 6 || value > 9) {
      throw FormatException('第${values.length + 1}爻须填整数 6、7、8 或 9');
    }
    values.add(value);
  }
  return values;
}

List<List<String>> _coins(Object input) {
  if (input is! List || input.length != 6) {
    throw const FormatException('须按初爻至上爻录入六组三钱');
  }
  final coins = <List<String>>[];
  for (final item in input) {
    if (item is! List ||
        item.length != 3 ||
        item.any((e) => e != '字' && e != '背')) {
      throw FormatException('第${coins.length + 1}掷须明确记录三枚钱的字或背');
    }
    coins.add(List<String>.from(item));
  }
  return coins;
}

// Version 1.5.2 displayed this advisory even on clashing earth branches.
// Drop only that known advisory, still comparing every underlying fact.
bool _legacyMonthHint(Object? input, Map<String, Object?> row) {
  if (input is! Map ||
      row['月破'] != true ||
      row['旬空'] != true ||
      row['五行'] != '土' ||
      input['日辰'] != '六冲、同五行' ||
      input['日冲提要'] != '此爻得月比扶或生助，旬空遇本日冲，先审本日冲空起用') {
    return false;
  }
  return _same(Map.of(input)..remove('日冲提要'), row['本爻月日']);
}

bool _same(Object? original, Object? verified) {
  if (original is Map && verified is Map) {
    return original.length == verified.length &&
        verified.entries.every(
          (entry) =>
              original.containsKey(entry.key) &&
              _same(original[entry.key], entry.value),
        );
  }
  if (original is List && verified is List) {
    if (original.length != verified.length) return false;
    for (var i = 0; i < original.length; i++) {
      if (!_same(original[i], verified[i])) return false;
    }
    return true;
  }
  if (verified is int && original is! int) return false;
  return original == verified;
}
