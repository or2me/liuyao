part of 'reading.dart';

// Require an earnings verb. A price, exam score or follower count on its
// own says nothing about whether the question concerns money.
const _earningsPattern =
    r'[赚挣](?:到|够|回|得|取|上)?(?:点|一些|一笔|多少|至少|超过|大约)?'
    r'(?:钱|收入|利润|现金|(?:人民币|[¥￥])?'
    r'(?:[0-9０-９][0-9０-９.,，．]*|[零一二两三四五六七八九十几百千万亿]+)'
    r'[百千万亿wWkK]?(?:元|块钱|美元|港币|人民币|美金|欧元|'
    r'块?(?=$|[呢吗么吧呀啊嘛了？?。！，,]|左右|以上)))';

/// Deliberately narrow. Only use the table when the requested result is clear.
/// The raw question never becomes part of a system instruction.
enum _Aim {
  money(
    '妻财',
    '钱款',
    '看钱能否到手，要把代表钱款的妻财爻和代表自己的世爻放在一起看。',
    '回款|欠款|尾款|货款|款项|到账|到帐|收款|求财|所求之财|财运|收回.{0,6}钱|收到.{0,4}(钱|款)|拿到.{0,4}(钱|款)|拿回.{0,4}钱|分红|退款|还钱|工资发放|'
        '笔钱.{0,9}(?:送到|送来|到手|收到|拿到|收回|要回|拿回|可得)|$_earningsPattern',
  ),
  document(
    '父母',
    '文书',
    '问书面结果，着重看文书能否落实。收到消息和拿到文件要分开看。',
    '文书|公文|合同|租约|证书|录用通知书|录取通知书|批文|书面通知|签证|许可证|证件',
  ),
  position(
    '官鬼',
    '职位',
    '问职位能否落实，要看官鬼与世爻的关系。面试消息只算中间进展。',
    '求职|入职|升职|升迁|晋升|转正|得到职位|拿到职位|找到工作|应聘|功名|录用|上岗|聘用|任职|拿到工作|面试通过|通过面试',
  ),
  exam(
    '父母',
    '学业',
    '问考试先看试卷、成绩和资格。若兼问功名，再以官鬼作旁证。',
    '考试|考研|成绩|高考|中考|考证|乡试|会试|殿试|中式|考上|考取|笔试',
  ),
  returnHome(
    '父母',
    '长辈归期',
    '看父母爻何时可动。先有音信和本人到家要分开判断。',
    '父亲|母亲|爸爸|妈妈|家父|家母|父母|我爸|我妈',
  ),
  visit('官鬼', '谒见', '问能否见到上级，先看所求见的人，再看世应及阻碍。', '谒贵|谒见贵人|拜见上级|面见上级'),
  proposal('', '议婚', '原问没有指定双方身份，先看世应之间的关系。收到回复和对方应允是两件事。', '求婚|议婚|允婚|订婚'),
  partner('兄弟', '合作', '问合作看同伴，也要看代表双方的世、应如何作用。', '合伙|合作'),
  competition('兄弟', '竞争', '兄弟爻可代表竞争者，需结合世爻看双方的力量。', '竞争');

  const _Aim(this.kin, this.name, this.reason, this.pattern);
  String get target => this == proposal ? '世应' : kin;
  final String kin;
  final String name;
  final String reason;
  final String pattern;
}

final _ambiguousAim = RegExp(
  '代问|代占|替|帮|父亲|母亲|爸|妈|哥哥|姐姐|弟弟|妹妹|孩子|儿子|女儿|丈夫|妻子|爱人|对象|男友|女友|朋友|'
  '男问|女问|婚|感情|恋爱|还是|或者|同时|另外|[？?].+|并非|不是|不问|无关',
);

final _questionText = RegExp(r'[\p{L}\p{N}]', unicode: true);
final _spaces = RegExp(r'\s+');
final _earnings = RegExp(_earningsPattern);
final _topicBreak = RegExp(r'[？?；;、]|同时|另外|还有|或者|还是|以及|并且|和');
final _topics = [
  RegExp('${_Aim.money.pattern}|收入|工资'),
  RegExp('${_Aim.position.pattern}|工作|事业|面试'),
  RegExp(_Aim.exam.pattern),
  RegExp(_Aim.document.pattern),
  RegExp('感情|婚姻|恋爱|复合|${_Aim.proposal.pattern}'),
];

bool hasQuestionText(String raw) => _questionText.hasMatch(raw);

bool _hasSeparateTopics(String question) {
  if (!_topicBreak.hasMatch(question)) return false;
  final topics = question
      .split(_topicBreak)
      .map((part) => _topics.indexWhere((pattern) => pattern.hasMatch(part)))
      .where((topic) => topic >= 0)
      .toSet();
  return topics.length > 1;
}

// A suggestion is optional. A short question may already give the whole goal.
String? questionHint(String raw) {
  final question = raw.replaceAll(_spaces, '');
  if (question.isEmpty) return null;
  if (!hasQuestionText(question)) return '请用文字写下想问的事。';
  if (_hasSeparateTopics(question)) return '涉及几件事，可以先问最在意的一件。';
  final core = question
      .replaceFirst(RegExp(r'^(?:请问|我想问问?|想问一下)?(?:今天|明天|本周|这周|本月|最近)?'), '')
      .replaceFirst(RegExp(r'[吗呢呀啊吧嘛？?！!。]+$'), '');
  if (RegExp(r'^(?:何时|什么时候|几时|会|能|能否)?(?:回来|回家|到家|联系我|回复我)$').hasMatch(core)) {
    return '可以补充一下，你问的是谁？';
  }
  if (RegExp(
    r'^[我他她]?(?:今天|明天|本周|这周|本月|最近|这件事|这事|此事|这个|那个|这次)?'
    r'(?:如何|怎么样|会怎样|能不能|行不行|能行|能成|能否成功|能成功|成不成|怎么办|可以|工作|感情|事业|财运)?$',
  ).hasMatch(core)) {
    return '可以写清楚想问的事和期待的结果。';
  }
  return null;
}

_Aim? _questionAim(Map<String, Object?> chart) {
  final question = (chart['占事'] as String?)?.replaceAll(_spaces, '') ?? '';
  if (_isHighStakesReading(chart) || question.isEmpty) return null;
  if (_earnings.hasMatch(question) &&
      (_ambiguousAim.hasMatch(question) || _hasSeparateTopics(question))) {
    return null;
  }
  // Only identify the person returning, never a parent asking for a child.
  if (RegExp(_Aim.returnHome.pattern).hasMatch(question) &&
      RegExp('归家|到家|回来|回家|何日回|何时回|返回|归来').hasMatch(question) &&
      !_ambiguousAim.hasMatch(
        question.replaceAll(RegExp(_Aim.returnHome.pattern), ''),
      ) &&
      !RegExp('代|帮|替|问我|问他|问她|回款|公文|工作|考试|且|和我').hasMatch(question)) {
    return _Aim.returnHome;
  }
  if (RegExp(_Aim.proposal.pattern).hasMatch(question) &&
      !_ambiguousAim.hasMatch(
        question.replaceAll(RegExp(_Aim.proposal.pattern), ''),
      ) &&
      !RegExp('工作|考试|回款|文书|款项').hasMatch(question)) {
    return _Aim.proposal;
  }
  if (_ambiguousAim.hasMatch(question)) return null;
  final subject = question.replaceAll('录用通知书', '文书');
  final matches = _Aim.values
      .where(
        (aim) =>
            aim != _Aim.returnHome &&
            aim != _Aim.proposal &&
            RegExp(aim.pattern).hasMatch(subject),
      )
      .toList();
  if (matches.contains(_Aim.exam) &&
      !RegExp(_Aim.position.pattern).hasMatch(subject.replaceAll('功名', ''))) {
    matches.remove(_Aim.position);
  }
  return matches.length == 1 ? matches.single : null;
}

typedef _Subject = ({Map<String, Object?> row, bool hidden});

List<_Subject> _subjects(Map<String, Object?> chart, _Aim aim) {
  final rows = (chart['六爻'] as List).cast<Map<String, Object?>>();
  return [
    for (final row in rows)
      if (aim == _Aim.proposal ? row['世应'] != null : row['六亲'] == aim.kin)
        (row: row, hidden: false)
      else if ((row['伏神'] as Map?)?['六亲'] == aim.kin)
        (row: row, hidden: true),
  ];
}

List<_Subject> _eligibleSubjects(Map<String, Object?> chart, _Aim aim) {
  final all = _subjects(chart, aim);
  if (all.length < 2) return all;
  final focus = _focusSubject(chart, aim);
  if (focus == null || focus.hidden) return all;
  if (aim == _Aim.returnHome && focus.row['动'] == true ||
      aim == _Aim.money &&
          focus.row['世应'] == '世' &&
          (focus.row['本爻月日'] as Map?)?['日冲提要'] != null) {
    return [focus];
  }
  return all;
}

String _subjectName(_Subject subject) =>
    "${subject.row['爻名']}${subject.hidden ? '下伏' : ''}${_lineFacts(subject.hidden ? subject.row['伏神'] as Map : subject.row)}";

String _subjectInstruction(Map<String, Object?> chart) {
  final aim = _questionAim(chart);
  if (aim == null) {
    return '本题须先辨实际占问对象。若身份或所求结果不明，明说还需确认什么，不猜性别、亲属或时限。';
  }
  final candidates = _eligibleSubjects(chart, aim).map(_subjectName).join('、');
  final focus = _focusSubject(chart, aim);
  return [
    if (aim == _Aim.proposal)
      '取世应为判断双方的依据，不推断性别身份。用神须选$candidates。'
    else
      '本题按${aim.name}取${aim.kin}，用神须选$candidates。伏神须选飞伏。',
    aim.reason,
    if (focus != null) _focusReason(chart, aim, focus),
    if (focus != null) _timingInstruction(chart, aim, focus),
    '多现时对照各爻受力，选与原问最切的一处为主，其余若能改变判断则列为反证。',
    '同位变爻或伏神不等于本爻。世应只说明双方关系，不代替用神的月日。',
  ].where((s) => s.isNotEmpty).join('\n');
}

bool _hasCalendar(Map<String, Object?> chart) =>
    chart['月建'] != null && chart['日辰'] != null;

String _plainCalendar(String source, String facts) {
  final relations = facts.split('、');
  if (relations.contains('同支')) return '与$source同支';
  if (relations.contains('六冲') && relations.contains('同五行')) {
    return source == '月建' ? '同属土但与月建相冲' : '同属土但逢日冲';
  }
  final effect = switch (relations.last) {
    '生爻' => '得$source生助',
    '克爻' => '受$source克制',
    '爻克之' => '此爻克$source',
    '爻生之' => '此爻生$source，力量外泄',
    _ => '得$source比扶',
  };
  return [
    effect,
    if (relations.contains('六合')) '与$source相合',
    if (relations.contains('六冲') && source == '日辰') '逢日冲',
  ].join('，');
}

/// Facts for one target, without converting the number of supports into odds.
String _subjectCondition(_Subject subject, Map<String, Object?> chart) {
  final row = subject.row;
  final kind = subject.hidden ? '伏神' : '本爻';
  final target = subject.hidden ? row['伏神'] as Map : row;
  final facts = row['$kind月日'] as Map?;
  final effects = <String>[
    if (subject.hidden)
      _elementDirections(
        '飞神',
        row['五行'] as String,
        '伏神',
        target['五行'] as String,
      )
    else if (row['世应'] == '世')
      '持世'
    else if (row['世应'] == '应')
      '临应',
    if (facts?['月令'] case final String month) _plainCalendar('月建', month),
    if (facts?['日辰'] case final String day) _plainCalendar('日辰', day),
    if (facts?['旬空'] == true && facts?['日冲提要'] == null) '旬空',
    if (target['地支'] == chart['月破']) '月破',
    if (facts?['日冲提要'] != null) '虽旬空，须先辨本日能否冲空起用',
    if (!subject.hidden && row['动'] == true) ...[
      '动化${_lineFacts(row['变爻'] as Map)}',
      if ((row['变爻'] as Map)['回头'] case final String effect) '回头$effect',
      if ((row['变爻月日'] as Map?)?['旬空'] == true) '化空',
      if ((row['变爻'] as Map)['地支'] == chart['月破']) '化月破',
    ] else if (!subject.hidden)
      '静爻',
  ];
  return effects.isEmpty ? '月日未齐，只列爻位。' : '${effects.join('，')}。';
}

class _LocalGuide extends StatelessWidget {
  const _LocalGuide(this.chart, {required this.onInspect});
  final Map<String, Object?> chart;
  final ValueChanged<int> onInspect;

  @override
  Widget build(BuildContext context) {
    final rows = (chart['六爻'] as List).cast<Map<String, Object?>>();
    final moving = rows.where((row) => row['动'] == true).toList();
    final host = rows[(chart['世爻'] as int) - 1];
    final guest = rows[(chart['应爻'] as int) - 1];
    final aim = _questionAim(chart);
    final candidates = aim == null ? <_Subject>[] : _subjects(chart, aim);
    final reading = LocalReading.fromChart(chart);
    final guidance = switch (aim) {
      _ when !_hasCalendar(chart) => '月建或日辰缺失。只看卦象与爻位，暂不判断旺衰、吉凶和应期。',
      _ when _isHighStakesReading(chart) => '此问只展示传统取法和盘面关系。现实判断须依据可核实的资料。',
      null => '世通常代表问卦的人，应可指对方或所问环境。需结合所问对象和想知道的结果取用。',
      _ => aim.reason,
    };
    final roleRelation = _elementDirections(
      '世',
      host['五行'] as String,
      '应',
      guest['五行'] as String,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FolioPassage(
          rubric: '初读',
          paragraphs: [reading.headline],
          isVerdict: true,
        ),
        if (reading._window case final window?)
          _ReadingWindow(chart, window.choice, explanation: window.why),
        _FolioRules(
          doubleTop: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  children: [
                    Text(_caseName(chart), style: _folioSubheading),
                    Text(
                      moving.isEmpty
                          ? '六爻皆静'
                          : "${moving.map((r) => r['爻名']).join('、')}动",
                      style: _folioSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  aim == null
                      ? '如何取用'
                      : aim == _Aim.proposal
                      ? '问议婚 · 先看世应'
                      : '问${aim.name} · 先看${aim.kin}爻',
                  style: _folioProse.copyWith(
                    color: _folioRed,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (aim != null && !reading.reason.contains(guidance))
                  Text(guidance, style: _folioProse),
                const SizedBox(height: 6),
                Text(
                  reading.reason,
                  style: aim == null ? _folioProse : _folioSmall,
                ),
                for (final candidate in candidates)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(
                            color: candidate.row['爻位'] == reading.position
                                ? _folioRed
                                : _folioRule,
                            width: 2,
                          ),
                        ),
                      ),
                      child: InkWell(
                        key: ValueKey("guide-line-${candidate.row['爻位']}"),
                        onTap: () => onInspect(candidate.row['爻位'] as int),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_subjectName(candidate)}  ›',
                                style: _folioProse.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                _subjectCondition(candidate, chart),
                                style: _folioProse.copyWith(
                                  fontSize: 14,
                                  color: _folioMuted,
                                  height: 1.65,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        _FolioDisclosure(
          key: const ValueKey('guide-relationships'),
          heading: '世应与动变 · $roleRelation',
          children: [
            Text(
              "世在${_lineName(host)}，应在${_lineName(guest)}。五行关系为$roleRelation，仍要看双方有无力量。",
            ),
            for (final row in moving)
              Text(
                "${row['爻名']}${_lineFacts(row)}，${_subjectCondition((row: row, hidden: false), chart)}",
              ),
            if (chart['动变三合候选'] case final List triads)
              Text("${triads.join('。')}。三合须再辨空破和月日，不能直接作成局论。"),
          ],
        ),
        const _FolioDisclosure(
          key: ValueKey('guide-terms'),
          heading: '用神、旬空和月破是什么意思？',
          children: [
            Text('用神是代表所问对象或结果的爻。同类六亲没有出现在本卦时，再查藏在爻下的伏神。'),
            Text('旬空指本旬未排到的两个地支。月破指与月建相冲的地支。两者都要结合其他生扶和动变来看，不能单独断成败。'),
            Text('动爻变出新爻。变爻反过来生助或克制原来的动爻，称为回头生或回头克。'),
          ],
        ),
      ],
    );
  }
}
