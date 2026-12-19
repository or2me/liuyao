export 'hexagram.dart';

import 'package:lunar/lunar.dart';

import 'hexagram.dart';

const lineNames = ['初爻', '二爻', '三爻', '四爻', '五爻', '上爻'];
const lineTypes = ['老阴', '少阳', '少阴', '老阳'];
const stems = '甲乙丙丁戊己庚辛壬癸';
const branches = '子丑寅卯辰巳午未申酉戌亥';
const _elements = '木火土金水';
const _branchElements = [4, 2, 0, 0, 2, 1, 1, 2, 3, 3, 2, 4];
const _relations = ['兄弟', '子孙', '妻财', '官鬼', '父母'];
const _spirits = ['青龙', '朱雀', '勾陈', '腾蛇', '白虎', '玄武'];
const _spiritStart = [0, 0, 1, 1, 2, 3, 4, 4, 5, 5];
const _palaceNames = ['坤', '震', '坎', '兑', '艮', '离', '巽', '乾'];
const _palaceElements = [2, 0, 4, 3, 2, 1, 0, 3];
const _palaceMasks = [0, 1, 3, 7, 15, 31, 23, 16];
const _hostPositions = [6, 1, 2, 3, 4, 5, 4, 3];
const _innerStems = '乙庚戊丁丙己辛甲';
const _outerStems = '癸庚戊丁丙己辛壬';
const _innerBranches = ['未巳卯', '子寅辰', '寅辰午', '巳卯丑', '辰午申', '卯丑亥', '丑亥酉', '子寅辰'];
const _outerBranches = ['丑亥酉', '午申戌', '申戌子', '亥酉未', '戌子寅', '酉未巳', '未巳卯', '午申戌'];

Map<String, String> _line(int mask, int index, int palaceElement) {
  final outer = index >= 3;
  final trigram = outer ? mask >> 3 : mask & 7;
  final stem = (outer ? _outerStems : _innerStems)[trigram];
  final branch = (outer ? _outerBranches : _innerBranches)[trigram][index % 3];
  final element = _branchElements[branches.indexOf(branch)];
  return {
    '干支': '$stem$branch',
    '地支': branch,
    '五行': _elements[element],
    '六亲': _relations[(element - palaceElement) % 5],
  };
}

String? _hexagramRelation(int mask) {
  final inner = _innerBranches[mask & 7];
  final outer = _outerBranches[mask >> 3];
  // 初四、二五、三上的地支须三对都冲或三对都合。
  final pairs = [
    for (var i = 0; i < 3; i++)
      (branches.indexOf(inner[i]), branches.indexOf(outer[i])),
  ];
  if (pairs.every((pair) => (pair.$1 - pair.$2).abs() == 6)) return '六冲';
  if (pairs.every((pair) => (pair.$1 + pair.$2) % 12 == 1)) return '六合';
  return null;
}

/// Parse the original civil time without Dart's silent overflow (e.g. Feb 30).
/// The returned UTC fields represent the clock at the casting site. Check the
/// supported interval here, not on the UTC or UTC+8 calendar, which can be
/// a different year at either boundary.
DateTime civilTimeAt(String timestamp) {
  final fields = RegExp(
    r'^(\d{4})-(\d\d)-(\d\d)[T ](\d\d):(\d\d)(?::(\d\d)(?:[.,]\d+)?)?(Z|([+-])(\d\d):(\d\d))$',
  ).firstMatch(timestamp);
  final instant = DateTime.tryParse(timestamp);
  if (instant == null || fields == null) {
    throw const FormatException('起卦时刻须含明确时区，如 +08:00');
  }
  final hours = int.parse(fields[9] ?? '0');
  final minutes = int.parse(fields[10] ?? '0');
  if (hours > 14 || minutes > 59 || (hours == 14 && minutes != 0)) {
    throw const FormatException('时区偏移无效');
  }
  final offset = Duration(
    minutes: (hours * 60 + minutes) * (fields[8] == '-' ? -1 : 1),
  );
  final local = instant.toUtc().add(offset);
  if (local.year != int.parse(fields[1]!) ||
      local.month != int.parse(fields[2]!) ||
      local.day != int.parse(fields[3]!) ||
      local.hour != int.parse(fields[4]!) ||
      local.minute != int.parse(fields[5]!) ||
      local.second != int.parse(fields[6] ?? '0')) {
    throw const FormatException('起卦日期或时间无效');
  }
  if (local.year < 1900 || local.year > 2100) {
    throw const FormatException('起卦地公历年份须在 1900 至 2100 年之间。古例可改用月建和日辰。');
  }
  return local;
}

/// Solar terms use the absolute instant. The day follows the original offset.
Map<String, String> calendarAt(String timestamp) {
  final local = civilTimeAt(timestamp);
  final instant = DateTime.parse(timestamp);
  final china = instant.toUtc().add(const Duration(hours: 8));
  final chinaCalendar = Solar.fromYmdHms(
    china.year,
    china.month,
    china.day,
    china.hour,
    china.minute,
    china.second,
  ).getLunar();
  final civilCalendar = Solar.fromYmd(
    local.year,
    local.month,
    local.day,
  ).getLunar();
  return {
    '年柱': chinaCalendar.getYearInGanZhiExact(),
    '月建': chinaCalendar.getMonthInGanZhiExact(),
    '日辰': civilCalendar.getDayInGanZhi(),
  };
}

String timestampWithOffset(DateTime time) {
  if (time.isUtc) return time.toIso8601String();
  final minutes = time.timeZoneOffset.inMinutes.abs();
  final sign = time.timeZoneOffset.isNegative ? '-' : '+';
  return '${time.toIso8601String()}$sign${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
}

Map<String, Object?> buildChart(
  List<int> values, {
  String question = '',
  String? timestamp,
  List<List<String>>? coins,
  List<String>? methods,
  String? historicalMonth,
  String? historicalDay,
}) {
  final base = hexagramMask(values);
  final changed = hexagramMask(values, changed: true);
  if (coins != null &&
      (coins.length != 6 ||
          List.generate(
            6,
            (i) => coinValue(coins[i]) != values[i],
          ).contains(true))) {
    throw const FormatException('钱面与爻值不符');
  }
  if (methods != null &&
      (methods.length != 6 || methods.any((method) => method.trim().isEmpty))) {
    throw const FormatException('需要六个投掷来源');
  }
  final calendar = timestamp == null ? null : calendarAt(timestamp);
  if (calendar != null && (historicalMonth != null || historicalDay != null)) {
    throw const FormatException('公历起卦时刻与古例月日须择一提供');
  }
  final month = calendar?['月建'] ?? historicalMonth;
  final day = calendar?['日辰'] ?? historicalDay;
  final monthBranch = month == null || month.isEmpty
      ? -1
      : branches.indexOf(month[month.length - 1]);
  final dayStem = day == null || day.length != 2 ? -1 : stems.indexOf(day[0]);
  final dayBranch = day == null || day.length != 2
      ? -1
      : branches.indexOf(day[1]);
  if ((month != null &&
          (monthBranch < 0 ||
              month.length > 2 ||
              (month.length == 2 &&
                  (!stems.contains(month[0]) ||
                      stems.indexOf(month[0]) % 2 != monthBranch % 2)))) ||
      (day != null &&
          (dayStem < 0 || dayBranch < 0 || dayStem % 2 != dayBranch % 2))) {
    throw const FormatException('月建或日辰无效');
  }
  final empty = dayStem < 0
      ? null
      : [
          branches[(dayBranch - dayStem + 10) % 12],
          branches[(dayBranch - dayStem + 11) % 12],
        ];
  final broken = monthBranch < 0 ? null : branches[(monthBranch + 6) % 12];

  final palaceTrigram = List<int>.generate(
    8,
    (i) => i,
  ).singleWhere((i) => _palaceMasks.contains(base ^ (i * 9)));
  final phase = _palaceMasks.indexOf(base ^ (palaceTrigram * 9));
  final host = _hostPositions[phase];
  final guest = (host + 2) % 6 + 1;
  final element = _palaceElements[palaceTrigram];
  final visible = [for (var i = 0; i < 6; i++) _line(base, i, element)];
  final present = visible.map((line) => line['六亲']).toSet();
  final rows = <Map<String, Object?>>[];
  for (var i = 0; i < 6; i++) {
    final line = visible[i];
    final moving = values[i] == 6 || values[i] == 9;
    final hidden = _line(palaceTrigram * 9, i, element);
    final transformation = moving ? _line(changed, i, element) : null;
    if (transformation != null) {
      final delta =
          (_elements.indexOf(line['五行']!) -
              _elements.indexOf(transformation['五行']!)) %
          5;
      if (delta == 1 || delta == 2)
        transformation['回头'] = delta == 1 ? '生' : '克';
    }
    rows.add({
      '爻位': i + 1,
      '爻名': lineNames[i],
      '爻值': values[i],
      '爻象': lineTypes[values[i] - 6],
      '动': moving,
      if (coins != null) '钱面': List<String>.of(coins[i]),
      if (methods != null) '方式': methods[i],
      ...line,
      if (i + 1 == host) '世应': '世',
      if (i + 1 == guest) '世应': '应',
      if (dayStem >= 0) '六神': _spirits[(_spiritStart[dayStem] + i) % 6],
      if (empty != null) '旬空': empty.contains(line['地支']),
      if (broken != null) '月破': broken == line['地支'],
      if (transformation != null) '变爻': transformation,
      if (!present.contains(hidden['六亲'])) '伏神': hidden,
    });
  }
  for (final row in rows) {
    for (final kind in ['本爻', '变爻', '伏神']) {
      final target = kind == '本爻' ? row : row[kind];
      if (target is! Map) continue;
      final branch = branches.indexOf(target['地支'] as String);
      if (monthBranch >= 0 || dayBranch >= 0) {
        final isVoid = empty?.contains(branches[branch]) ?? false;
        final dayClash = dayBranch >= 0 && (branch + 6) % 12 == dayBranch;
        // Opposite earth branches (辰戌、丑未) share an element. Monthly
        // opposition still rules out a simple "supported by month" hint.
        final monthSupports =
            monthBranch >= 0 &&
            branches[branch] != broken &&
            (_branchElements[branch] - _branchElements[monthBranch]) % 5 <= 1;
        row['$kind月日'] = {
          if (monthBranch >= 0) '月令': _calendarRelation(branch, monthBranch),
          if (dayBranch >= 0) '日辰': _calendarRelation(branch, dayBranch),
          if (empty != null) '旬空': isVoid,
          if (isVoid) '下次值日': _nextDayOfBranch(branch, dayStem, dayBranch),
          if (kind == '本爻' && dayClash && isVoid && monthSupports)
            '日冲提要': '此爻得月比扶或生助，旬空遇本日冲，先审本日冲空起用',
          if (kind == '变爻' && target['回头'] == '克' && dayStem >= 0)
            '下次冲变支日': _nextDayOfBranch((branch + 6) % 12, dayStem, dayBranch),
        };
      }
    }
    if (row['变爻'] case final Map changedLine) {
      final before = row['地支'] as String;
      final after = changedLine['地支'] as String;
      final relation = _branchRelation(
        branches.indexOf(before),
        branches.indexOf(after),
      );
      const forward = {'亥子', '寅卯', '巳午', '申酉', '丑辰', '辰未', '未戌', '戌丑'};
      final change = [
        if (relation != null) relation,
        if (forward.contains('$before$after')) '化进',
        if (forward.contains('$after$before')) '化退',
      ];
      if (change.isNotEmpty) row['同位动变'] = change;
    }
  }
  final triads = _movingTriads(rows);
  return {
    '版本': 1,
    '占事': question.trim(),
    if (timestamp != null) '起卦时刻': timestamp,
    if (timestamp != null) '历法': '立春交节换年，十二节交节换月，起卦地点所记民用时间零点换日',
    '年柱': calendar?['年柱'],
    '月建': month,
    '日辰': day,
    if (dayStem >= 0)
      '次日起十二日干支': [
        for (var offset = 1; offset <= 12; offset++)
          '${stems[(dayStem + offset) % 10]}${branches[(dayBranch + offset) % 12]}',
      ],
    if (triads.isNotEmpty) '动变三合候选': triads,
    '旬空': empty,
    '月破': broken,
    '本卦': nameForMask(base),
    '本卦码': base,
    '卦性': _hexagramRelation(base),
    '之卦': base == changed ? null : nameForMask(changed),
    '之卦码': base == changed ? null : changed,
    '之卦卦性': base == changed ? null : _hexagramRelation(changed),
    '卦宫': '${_palaceNames[palaceTrigram]}宫${_elements[element]}',
    '宫序': ['本宫', '一世', '二世', '三世', '四世', '五世', '游魂', '归魂'][phase],
    '世爻': host,
    '应爻': guest,
    '爻序': '初至上，由下而上',
    '六爻': rows,
  };
}

String _nextDayOfBranch(int wanted, int dayStem, int dayBranch) {
  final offset = (wanted - dayBranch - 1) % 12 + 1;
  return '${stems[(dayStem + offset) % 10]}${branches[wanted]}';
}

String? _branchRelation(int line, int other) {
  if (line == other) return '同支';
  if ((line + 6) % 12 == other) return '六冲';
  if ((line + other) % 12 == 1) return '六合';
  return null;
}

// The direction is always from the month/day to this exact line.
String _calendarRelation(int line, int calendar) {
  const relations = ['同五行', '生爻', '克爻', '爻克之', '爻生之'];
  final effect =
      relations[(_branchElements[line] - _branchElements[calendar]) % 5];
  return [?_branchRelation(line, calendar), effect].join('、');
}

// Only records where each member occurs. The reading still has to weigh
// the month, day, emptiness and the strength of the participating lines.
List<String> _movingTriads(List<Map<String, Object?>> rows) {
  final moving = rows.where((row) => row['动'] == true).toList();
  if (moving.length < 2) return [];
  final positions = <String, List<String>>{};
  for (final row in moving) {
    final line = row['爻名'];
    final before = row['地支'] as String;
    final after = (row['变爻'] as Map)['地支'] as String;
    (positions[before] ??= []).add('$line动');
    (positions[after] ??= []).add('$line化');
  }
  const triads = {'申子辰': '水', '亥卯未': '木', '寅午戌': '火', '巳酉丑': '金'};
  return [
    for (final entry in triads.entries)
      if (entry.key.split('').every(positions.containsKey))
        '${entry.key}合${entry.value}候选（${entry.key.split('').map((branch) => '$branch见${positions[branch]!.join('、')}').join('，')}）',
  ];
}

int coinValue(List<String> coins) {
  if (coins.length != 3 || coins.any((face) => face != '字' && face != '背')) {
    throw const FormatException('每掷须有三个明确的钱面：字或背');
  }
  return 6 + coins.where((face) => face == '背').length;
}
