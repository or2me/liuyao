part of 'reading.dart';

typedef _TimingChoice = ({int position, String kind, String day, String text});

/// Candidate days are relative to the civil date recorded on the cast, never
/// to the device's current clock. Ambiguous/long horizons get no exact days.
bool _withinHorizon(Map<String, Object?> chart, int offset) {
  if (offset < 0 || offset > 12) return false;
  final question = _asciiDigits(chart['占事'] as String);
  if (RegExp(
    r'下周|下星期|下月|下个月|年|季度|季节|春季|夏季|秋季|冬季|大后天|[上下中]旬|今明两天|[一二两三四五六七八九十0-9]+[日天](?:之|以)?后|[0-9一二三四五六七八九十两]+\s*个?\s*月|'
    r'\d+号|周[一二三四五六日天]|星期[一二三四五六日天]|工作日|[0-9]+[-./][0-9]+',
  ).hasMatch(question)) {
    return false;
  }
  final windows = [
    RegExp('今日|今天|本日|当天|当日|今晚|今夜'),
    RegExp('明日|明天|明晚'),
    RegExp('后天|后日(?!期|程|常|子)'),
  ];
  var explicit = false;
  for (final (day, pattern) in windows.indexed) {
    if (!pattern.hasMatch(question)) continue;
    if (day != offset) return false;
    explicit = true;
  }
  // A rolling week and the rest of the calendar week are different limits.
  final intervals = RegExp(
    r'([0-9一二两三四五六七八九十]+)\s*个?\s*(天|日|周|星期|礼拜)(?:之|以)?内',
  );
  const names = [
    '零',
    '一',
    '二',
    '三',
    '四',
    '五',
    '六',
    '七',
    '八',
    '九',
    '十',
    '十一',
    '十二',
  ];
  for (final interval in intervals.allMatches(question)) {
    final token = interval[1]!.replaceAll('两', '二');
    final count = int.tryParse(token) ?? names.indexOf(token);
    final days = count * (const {'天', '日'}.contains(interval[2]) ? 1 : 7);
    if (days < 1 || days > 12 || offset > days) return false;
    explicit = true;
  }
  final week = RegExp('本周|这周|本星期|这个星期|周末').hasMatch(question);
  final month = RegExp('本月|这个月|月底|月末').hasMatch(question);
  if (week || month) {
    final stamp = chart['起卦时刻'] as String?;
    if (stamp == null) return offset == 0;
    final start = civilTimeAt(stamp);
    if (week && start.weekday + offset > DateTime.sunday) return false;
    if (month && start.add(Duration(days: offset)).month != start.month) {
      return false;
    }
    explicit = true;
  }
  return explicit ||
      RegExp('近日|近期|何时|什么时候|哪[天日]|几[天日]|何日|多久|快慢').hasMatch(question);
}

Map<String, _TimingChoice> _engineTimingChoices(Map<String, Object?> chart) {
  if (!_hasCalendar(chart) || _isHighStakesReading(chart)) return const {};
  final days = chart['次日起十二日干支'] as List? ?? const [];
  final result = <String, _TimingChoice>{};
  String label(String day, {bool today = false}) {
    final stamp = chart['起卦时刻'] as String?;
    if (stamp == null) return day;
    final offset = today ? 0 : days.indexOf(day) + 1;
    final civil = civilTimeAt(stamp).add(Duration(days: offset));
    return '${civil.year}年${civil.month}月${civil.day}日（$day）';
  }

  bool allowed(String day) {
    final index = days.indexOf(day);
    return index >= 0 && _withinHorizon(chart, index + 1);
  }

  for (final row in (chart['六爻'] as List).cast<Map<String, Object?>>()) {
    final position = row['爻位'] as int;
    final name = row['爻名'] as String;
    final original = row['本爻月日'] as Map?;
    if (original?['日冲提要'] != null && _withinHorizon(chart, 0)) {
      result['$name·本日冲空'] = (
        position: position,
        kind: '本爻',
        day: chart['日辰'] as String,
        text:
            '本日${label(chart['日辰'] as String, today: true)}冲${_lineName(row)}之空，可观察是否起用。',
      );
    }
    for (final kind in ['本爻', '变爻', '伏神']) {
      final facts = row['$kind月日'] as Map?;
      if (facts?['下次值日'] case final String day) {
        // A supported empty line clashed today needs a separate judgment.
        if (facts?['日冲提要'] == null && allowed(day)) {
          result['$name·$kind值日'] = (
            position: position,
            kind: kind,
            day: day,
            text: '${label(day)}为$name$kind的下次值日，可观察该爻能否填实起用。',
          );
        }
      }
      if (facts?['下次冲变支日'] case final String day) {
        if (allowed(day)) {
          result['$name·冲变支日'] = (
            position: position,
            kind: '变爻',
            day: day,
            text: '候${label(day)}冲$name变支，观察回头克能否缓解。',
          );
        }
      }
    }
  }
  return result;
}

String _watchLabel(Map<String, Object?> chart, _TimingChoice choice) {
  final day = choice.day;
  final today = chart['日辰'] == day;
  final days = chart['次日起十二日干支'] as List? ?? const [];
  final n = today ? 0 : days.indexOf(day) + 1;
  if (!today && n == 0) return '$day日';
  final relative = today
      ? '起卦当天'
      : n == 1
      ? '起卦次日'
      : '起卦后第 $n 天';
  if (chart['起卦时刻'] case final String stamp) {
    final base = civilTimeAt(stamp);
    final date = base.add(Duration(days: n));
    final y = date.year == base.year ? '' : '${date.year}年';
    return '$y${date.month}月${date.day}日 · $day日';
  }
  return '$relative · $day日';
}

// On the two sides of a solar term the same civil day can produce two
// different month pillars. A recorded time may only be precise to a minute.
// Flag this interval without changing the computed month or rounding time.
String? _nearTerm(Map<String, Object?> chart) {
  final stamp = chart['起卦时刻'] as String?;
  if (stamp == null) return null;
  final utc = DateTime.parse(stamp).toUtc();
  // The twelve month boundaries fall early in each month. Also avoid
  // projecting a boundary check beyond the supported civil year endpoints.
  if (utc.day < 2 || utc.day > 10 || utc.year < 1900 || utc.year > 2100) {
    return null;
  }
  const margin = Duration(minutes: 2);
  final before = calendarAt(utc.subtract(margin).toIso8601String());
  final after = calendarAt(utc.add(margin).toIso8601String());
  if (before['月建'] == after['月建']) return null;
  final year = before['年柱'] == after['年柱'] ? '' : '，年柱也在此时更换';
  return '起卦时间在交节前后两分钟内。月建从${before['月建']}转为${after['月建']}$year。按所记时刻取${chart['月建']}月，请核对时间和时区。';
}

class _BoundaryNote extends StatelessWidget {
  const _BoundaryNote(this.warning);
  final String warning;
  @override
  Widget build(BuildContext context) => Padding(
    key: const ValueKey('term-boundary'),
    padding: const EdgeInsets.only(top: 12, bottom: 14),
    child: Text(
      warning,
      style: _folioProse.copyWith(color: _folioRed, fontSize: 15),
    ),
  );
}
