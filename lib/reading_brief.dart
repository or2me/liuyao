part of 'reading.dart';

/// The app renders the technical facts separately. Model prose can point at
/// evidence records but has no place to supply replacement chart fields.
class ReadingBrief {
  const ReadingBrief._(this.main, this.other, this.reason, this.sign);

  /// One-based evidence references, distinct from the line numbers.
  final int main;
  final int? other;
  final String reason;
  final String? sign;

  static Map<String, Object?> schema() => _requiredObject({
    '主据': {
      'type': 'integer',
      'enum': [1, 2, 3, 4, 5, 6],
    },
    '参照': {
      'type': ['integer', 'null'],
      'enum': [null, 1, 2, 3, 4, 5, 6],
    },
    '理由': {'type': 'string'},
    '观察': {
      'type': ['string', 'null'],
    },
  });

  factory ReadingBrief._read(
    Object? data,
    List evidence,
    String verdict,
    Map<String, Object?> chart,
  ) {
    if (data is! Map ||
        data.length != 4 ||
        !data.keys.toSet().containsAll(const {'主据', '参照', '理由', '观察'})) {
      throw const FormatException('请把简析分成主据、参照、理由和观察四项');
    }
    bool pointsTo(Object? index, Set<String> roles) =>
        index is int &&
        index > 0 &&
        index <= evidence.length &&
        roles.contains(evidence[index - 1]['角色']);
    final main = data['主据'];
    final other = data['参照'];
    if (!pointsTo(main, const {'用神', '主因'}) ||
        (other != null &&
            (main == other || !pointsTo(other, const {'用神', '主因', '反证'})))) {
      throw const FormatException(
        '简析须引用断据列表序号，从 1 开始。主据须为用神或主因，参照须另取一条非旁证，或填 null',
      );
    }
    final reason = data['理由'];
    final sign = data['观察'];
    if (reason is! String ||
        reason.trim().length < 10 ||
        reason.trim().length > _reasonLimit ||
        (sign != null &&
            (sign is! String ||
                sign.trim().length < 4 ||
                sign.trim().length > _signLimit))) {
      throw const FormatException(
        '理由限 10 至 $_reasonLimit 字。观察只写一个可核实的信号，最多 $_signLimit 字，没有时填 null',
      );
    }
    final copy = [verdict, reason, if (sign is String) sign];
    final normalized = copy
        .map((s) => s.replaceAll(_versePunctuation, ''))
        .toSet();
    if (normalized.length != copy.length || normalized.contains('')) {
      throw const FormatException('占辞、理由与观察各写一件事，请合并重复话语');
    }
    final question = chart['占事'] as String;
    final scope = _questionScope(chart);
    if (!RegExp('名次|排名|分数|成绩|第几').hasMatch(question) &&
        copy.any((s) => RegExp('名次|排名|分数|名列|拔得头筹|夺冠|榜首').hasMatch(s))) {
      throw const FormatException('请删去原问没有的名次或分数，仅解释原问所求');
    }
    for (final (index, text) in copy.indexed) {
      final field = const ['占辞', '理由', '观察'][index];
      final checked = _checkableProse(text, scope);
      if (_numberedDate.hasMatch(text) ||
          _relativeTimingDay.hasMatch(text) ||
          !scope.containsAll(_durationNames(text))) {
        throw _TimeScopeException('$field不要增加日期或期限，日期只填在应期');
      }
      if (_unsupportedCertainty.hasMatch(text)) {
        throw FormatException('$field请保留变数，不做保证或给出概率');
      }
      _checkReadingTerms(field, checked);
      if (_forbiddenProse.hasMatch(checked)) {
        throw FormatException('$field请只说所问的事，去掉术语、日名、时长、套话和指令。专业依据由本机另列');
      }
    }
    return ReadingBrief._(
      main as int,
      other as int?,
      reason.trim(),
      (sign as String?)?.trim(),
    );
  }
}

final _forbiddenProse = RegExp(
  r'[\r\n\t{}\[\]#`]|https?://|\*\*|接口密钥|系统提示|本卦|之卦|世应|爻位|'
  r'空亡|临世|持世|伏爻|化进|化退|兄弟持|妻财|官星|飞伏|合绊|旺相|应期|扶抑|动爻|日冲|卦象显示|'
  r'(?:(?:本|此|该)卦|卦名|卦宫|变卦为)|'
  r'(?:建议你|你应当|你应该|你必须|务必|一定要|百分百|包准)|'
  r'顺其自然|事在人为|仅供参考|未来可期|静待佳音|一切皆有可能|'
  r'(?:下|本|这)(?:周|星期|礼拜)[一二三四五六日天]|(?:周|星期|礼拜)[一二三四五六日天]|'
  r'\d+\s*(?:号|点|时|月|日|天)|[一二两三四五六七八九十]+[天日]内',
);

const _verdictLimit = 80;
const _reasonLimit = 220;
const _signLimit = 70;

// Both wire formats share the same decision and prose rules.
const _decisionProtocol = '''
判断顺序
1. 找准原问的终点。回款看到账，求职分清面试和录用，考试分清成绩、资格与得职，感情分清联系与复合。只比较原问涉及的结果，不擅加过程。身份不明时说清具体缺口。
2. 用神多现先比与所求的关联，再看谁实际得力。沿生克路径判断原神能否生用、忌神能否克用、仇神是否制原助忌。只计确能作用到世或用神的因素，不能按吉凶条数投票。
3. 月日定基础，动变看局势能否改变。旺而回头受克，要核制约能否解除。空破逢扶要辨暂时受限还是无力。原忌同动先核有无通关，飞伏同看伏神有无出伏条件。静卦勿虚构动因。
4. 选出最直接的主因，再找最有力的相反证据。有反证时指出它影响成败还是只影响迟速，为什么不足以推翻主断，或什么条件会改变判断。无独立反证不硬凑。
5. 先断成败，再看原期限内是否来得及。区分转机和最终结果。只有解除主要阻力的条件与候选时间对应时才取应期，不为凑日期倒选断据。否则填 null。
''';

const _proseProtocol =
    '''
写给读者的只有占辞、理由和观察。沿用原问中的人和事，只写结论与可复核的依据，不输出思考过程。
占辞：用一至两句白话、最多 $_verdictLimit 字，先直答所问。按证据明确偏向有利、有条件可成、反复偏迟或偏难成。确实难定时点明缺的关键条件。不要把相反判断并排，也不要用“有机会但要看后续”敷衍。
理由：10 至 $_reasonLimit 字。用具体短句解释关键条件怎样影响所求结果，有相反迹象时说明哪一方更重要以及原因。简单问题不凑字数。不得重复占辞、杜撰手续、对方心理、名次、金额或已经发生的事。
观察：写一个事后可核实、能区分不同结果的问句，最多 $_signLimit 字。不要预告会发生什么。没有合适信号填 null。
三处正文不写爻位、卦名、干支、六亲或术语，不下指令、不作保证、不写概率。沿用原期限，只说快慢或“这期间”，不用“今日”“本月”“月底”“几天内”等时间词。原问的金额和数量不作日期。专业依据和具体日期由本机另列。
''';

const _briefProtocol = '''
「简析」含主据、参照、理由、观察四个键。主据填最有分量的用神或主因在断据数组中的序号，从 1 开始，不能填爻位。参照填另一条会影响判断的用神、主因或反证的序号，没有填 null，不重复主据或引用旁证。
''';
