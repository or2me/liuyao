part of 'reading.dart';

// No scoring by number of signs. Prefer a role intrinsic to the question,
// then an unambiguous moving line. Leave ties visible for a human reader.
_Subject? _focusSubject(Map<String, Object?> chart, _Aim aim) {
  final choices = _subjects(chart, aim);
  if (choices.length == 1) return choices.single;
  final host = choices.where((s) => !s.hidden && s.row['世应'] == '世');
  final moving = choices.where((s) => !s.hidden && s.row['动'] == true);
  if (host.isNotEmpty && (aim == _Aim.money || aim == _Aim.proposal)) {
    return host.single;
  }
  if (moving.length == 1) return moving.single;
  if (host.isNotEmpty && aim == _Aim.position) return host.single;
  return null;
}

String _focusReason(Map<String, Object?> chart, _Aim aim, _Subject focus) {
  final name = _subjectName(focus);
  if (aim == _Aim.proposal) return '以世爻看自己，以应爻看对方，先辨双方能否相就。';
  if (focus.hidden) return '本卦不见明现的${aim.kin}，先看伏神与飞神的关系。';
  if (_subjects(chart, aim).length == 1) return '本卦只见一处${aim.kin}，取$name。';
  if (focus.row['世应'] == '世' && aim == _Aim.money) {
    return '财爻多现，$name持世，先看这笔钱能否到自己手里，再对照其余财爻。';
  }
  if (focus.row['动'] == true) return '同类爻多现，$name发动，先看它的变化，再与静爻比较。';
  return '$name持世，先看它与所问结果的关系。';
}

typedef _Window = ({String key, _TimingChoice choice, String why});

// One observation window at most. An empty line under restraint cannot
// promise an outcome just because its branch appears on the calendar.
_Window? _focusWindow(Map<String, Object?> chart, _Aim aim, _Subject focus) {
  final choices = _engineTimingChoices(chart);
  if (choices.isEmpty) return null;
  final row = focus.row;
  final name = row['爻名'];
  final base = focus.hidden ? row['伏神'] as Map : row;
  final layer = focus.hidden ? '伏神' : '本爻';
  final conditions = row['$layer月日'] as Map?;
  final month = conditions?['月令'] as String? ?? '';
  final day = conditions?['日辰'] as String? ?? '';
  final supportedNow = _hasSupport(month) || _hasSupport(day);
  _Window? at(String key, String why) {
    final choice = choices[key];
    return choice == null ? null : (key: key, choice: choice, why: why);
  }

  if (!focus.hidden && conditions?['日冲提要'] != null) {
    return at('$name·本日冲空', '得月扶而空，起卦日又逢冲，先看当日，不能一律推到出空以后。');
  }
  if (focus.hidden) {
    final suppressed = _correctElementEffect(
      row['五行'] as String,
      '克',
      base['五行'] as String,
    );
    if (suppressed || !supportedNow || base['地支'] == chart['月破']) return null;
  } else {
    if ((row['变爻'] as Map?)?['回头'] == '克') {
      return at('$name·冲变支日', '本位动爻受变爻所克，先看这层阻力有无缓解。');
    }
    // Where a source is checked by its own transformation, a day that both
    // clashes with that new branch and combines with the focus is significant.
    final target = branches.indexOf(base['地支'] as String);
    final support = <_Window>[];
    for (final other in (chart['六爻'] as List).cast<Map>()) {
      final changed = other['变爻'] as Map?;
      if (changed?['回头'] != '克' ||
          other['月破'] == true ||
          !_correctElementEffect(
            other['五行'] as String,
            '生',
            base['五行'] as String,
          )) {
        continue;
      }
      final clash = (branches.indexOf(changed!['地支'] as String) + 6) % 12;
      if ((target + clash) % 12 != 1) continue;
      final option = at(
        "${other['爻名']}·冲变支日",
        "${other['爻名']}${other['地支']}${other['五行']}生$name，却受回头克。${branches[clash]}日既冲变支${changed['地支']}，又合$name${base['地支']}。",
      );
      if (option != null) support.add(option);
    }
    if (support.length == 1) return support.single;
    if ((row['变爻月日'] as Map?)?['旬空'] == true &&
        (row['变爻'] as Map?)?['地支'] != chart['月破'] &&
        (row['变爻'] as Map?)?['六亲'] == base['六亲']) {
      return at('$name·变爻值日', '动爻仍化同类，变爻落空，先看变爻填实。');
    }
    if (base['地支'] == chart['月破'] || !supportedNow) return null;
  }
  return at(
    '$name·$layer值日',
    '${focus.hidden ? '伏神' : '用神'}得扶而空，逢值可以观察条件是否转变。',
  );
}

String _timingInstruction(
  Map<String, Object?> chart,
  _Aim aim,
  _Subject focus,
) {
  final w = _focusWindow(chart, aim, focus);
  if (w == null) return '';
  return '优先复核「${w.key}」。${w.why}若采纳，须同时选择相同爻位和层次的用神或主因。不满足时不定日。';
}

// Local summaries are conditional readings of the chart. Neither the historical
// examples nor the outcome of any previous cast participates in these rules.
class LocalReading {
  const LocalReading._(
    this.headline,
    this.reason, {
    this.position,
    this._window,
  });

  final String headline, reason;
  final int? position;
  final _Window? _window;
  String? get timing => _window?.choice.text;
  String? get timingReason => _window?.why;

  factory LocalReading.fromChart(Map<String, Object?> chart) {
    if (!_hasCalendar(chart)) {
      return const LocalReading._('月日未齐，先核对卦象。', '缺少月建或日辰，不能比较旺衰，也不排应期。');
    }
    if (_isHighStakesReading(chart)) {
      return const LocalReading._(
        '此问只供查阅传统取法。',
        '保留本卦、动变和月日关系，不据此判断现实结果、日期或行动。',
      );
    }
    final aim = _questionAim(chart);
    final rows = (chart['六爻'] as List).cast<Map<String, Object?>>();
    final host = rows[(chart['世爻'] as int) - 1];
    final guest = rows[(chart['应爻'] as int) - 1];
    final moving = rows.where((r) => r['动'] == true).toList();
    if (aim == null) {
      final change = switch (moving.length) {
        0 => '六爻皆静，先看世应与月日。',
        1 => "${moving.single['爻名']}独动，先看这一爻如何变化。",
        _ => '有${moving.length}个动爻，先看哪些与所问的人或事有关。',
      };
      return LocalReading._(
        change,
        '世爻代表问卦的人，应爻通常代表对方或所求。所问对象或结果不够明确，暂不指定用神。',
        position: moving.length == 1 ? moving.single['爻位'] as int : null,
      );
    }
    final focus = _focusSubject(chart, aim);
    if (focus == null) {
      return LocalReading._(
        '${aim.name}有多处可取，需先分清主次。',
        '同类爻多现，没有单独持世或发动的明确线索。逐一比较下方的月日与动变，暂不定日期。',
      );
    }
    final row = focus.row;
    final target = focus.hidden ? row['伏神'] as Map : row;
    final element = target['五行'] as String;
    final facts = row[focus.hidden ? '伏神月日' : '本爻月日'] as Map;
    final month = facts['月令'] as String;
    final day = facts['日辰'] as String;
    final onBreak = target['地支'] == chart['月破'];
    final monthHelps = !onBreak && _hasSupport(month);
    final dayHelps = _hasSupport(day);
    final restrained = month.contains('克爻') || day.contains('克爻');
    final flyingBlocks =
        focus.hidden &&
        _correctElementEffect(row['五行'] as String, '克', element);
    // A hidden target can also be the branch revealed by this very line.
    // Display both facts without treating the moving line as a fixed barrier.
    final revealed =
        focus.hidden &&
        (row['变爻'] as Map?)?['地支'] == target['地支'] &&
        (row['变爻'] as Map?)?['六亲'] == target['六亲'];
    final hostBlocks =
        !focus.hidden &&
        row['世应'] != '世' &&
        _correctElementEffect(host['五行'] as String, '克', element);
    final change = focus.hidden ? null : row['变爻'] as Map?;
    final counter = change?['回头'] == '克';
    final blockedChange =
        change != null &&
        (change['地支'] == chart['月破'] || (row['变爻月日'] as Map?)?['旬空'] == true);
    final opposition = moving
        .where(
          (r) =>
              r != row &&
              r['月破'] != true &&
              r['旬空'] != true &&
              (r['变爻'] as Map?)?['回头'] != '克' &&
              _correctElementEffect(r['五行'] as String, '克', element),
        )
        .toList();
    final window = _focusWindow(chart, aim, focus);
    final preface = _focusReason(chart, aim, focus);
    final theme = switch (aim) {
      _Aim.document => '拿到文书',
      _Aim.money => '拿到钱款',
      _Aim.exam => '考试过关',
      _Aim.visit => '见到对方',
      _Aim.position => '职位落实',
      _Aim.returnHome => '长辈归家',
      _Aim.proposal => '双方议定婚事',
      _Aim.partner => '合作谈成',
      _Aim.competition => '竞争形势',
    };
    final String summary;
    final String because;
    if (aim == _Aim.proposal || aim == _Aim.partner) {
      final relation = _elementDirections(
        '世',
        host['五行'] as String,
        '应',
        guest['五行'] as String,
      );
      final tension =
          relation.contains('克') || host['月破'] == true || guest['月破'] == true;
      summary = tension ? '$theme还有阻力，要看双方能否协调。' : '$theme有希望，还要看双方能否谈妥。';
      because = '世在${host['爻名']}，应在${guest['爻名']}，$relation。${aim.reason}';
    } else if (aim == _Aim.competition) {
      summary = '竞争的强弱，要和自身的处境一起看。';
      because = '$preface${aim.reason}';
    } else if (revealed && flyingBlocks) {
      summary = '$theme仍有变数，眼前的阻力也可能发生变化。';
      because =
          '$preface飞神克伏，但${row['爻名']}发动又化出与伏神同支的${aim.kin}。'
          '${row['月破'] == true ? '飞神本身又逢月破，制伏的力量也要重新衡量。' : '这两项须合看，不能只凭飞神克伏断定成败。'}';
    } else if (flyingBlocks || counter || opposition.isNotEmpty) {
      summary = '$theme还有阻力，眼下还难说能办成。';
      because =
          preface +
          (flyingBlocks
              ? '伏神受飞神克制，单凭出空还不足以判断能否落实。'
              : counter
              ? '变爻回头克本爻，还要看这股约束能否解除。'
              : "${opposition.map((e) => e['爻名']).join('、')}发动克用，先核这层阻力。");
    } else if (facts['日冲提要'] != null) {
      summary = window?.key.endsWith('本日冲空') == true
          ? '$theme有转机，可先看起卦当天。'
          : '$theme有转机，具体时间仍难确定。';
      because = '$preface用神虽然旬空，但得月扶又逢日冲，属于有气逢冲，起卦当天就可能起作用。';
    } else if (onBreak || blockedChange) {
      summary = '$theme可能要多等一阵。';
      because =
          preface +
          (onBreak ? '用神逢月破，' : '') +
          (blockedChange
              ? "变爻${change['地支'] == chart['月破'] ? '月破' : '旬空'}，眼前难定。"
              : '还要等能扶起它的条件。');
    } else if (facts['旬空'] == true || focus.hidden) {
      summary = monthHelps || dayHelps
          ? '$theme有望，眼下还要等一等。'
          : '$theme的条件还不够明确。';
      because =
          preface +
          (facts['旬空'] == true ? '用神旬空，须分清是否有扶助、何时填实。' : '伏神未明现，需看飞伏间的生克。');
    } else if ((aim == _Aim.position || aim == _Aim.visit) && hostBlocks) {
      summary = '$theme仍有阻碍。';
      because = '$preface世爻克用，所求与自身眼下的条件相牵制，需结合官鬼能否得扶。';
    } else if (restrained || (day.contains('六冲') && !monthHelps)) {
      summary = '$theme仍有牵制，尚难定论。';
      because =
          preface +
          (monthHelps || dayHelps ? '月日之间一扶一抑，不能只取有利的一面。' : '日月有冲克，仍需看有无生扶解救。');
    } else if (monthHelps || dayHelps || change?['回头'] == '生') {
      summary = '$theme有希望，仍有待落实。';
      because =
          preface +
          (change?['回头'] == '生' ? '变爻回头生用，变化中有扶助。' : '用神得月日扶助，暂未见直接克制它的有效动爻。');
    } else {
      summary = '$theme暂时缺少明确的判断条件。';
      because = '$preface仅凭本爻动静，难以确定结果。';
    }
    return LocalReading._(
      summary,
      because,
      position: row['爻位'] as int,
      window: window,
    );
  }
}

bool _hasSupport(String relation) =>
    relation.split('、').any((s) => s == '生爻' || s == '同五行') &&
    !relation.contains('六冲');
