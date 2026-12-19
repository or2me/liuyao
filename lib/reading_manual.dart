part of 'reading.dart';

/// An independent notebook. It never writes to the cast on the table.
class ManualCastPage extends StatefulWidget {
  const ManualCastPage({
    super.key,
    this.initialQuestion = '',
    this.initialImport = false,
  });

  final String initialQuestion;
  final bool initialImport;

  @override
  State<ManualCastPage> createState() => _ManualCastPageState();
}

class _ManualCastPageState extends State<ManualCastPage> {
  late final _question = TextEditingController(text: widget.initialQuestion);
  final _time = TextEditingController(text: _now());
  final _json = TextEditingController();
  final _values = <int>[];
  final _sessions = <String, ReadingSession>{};
  int? _editing;
  late bool _importing = widget.initialImport;
  bool _opening = false;
  String? _error;
  Map<String, Object?>? _chart;

  bool get _invalidQuestion =>
      !_importing &&
      _question.text.trim().isNotEmpty &&
      !hasQuestionText(_question.text);

  static String _now() =>
      timestampWithOffset(DateTime.now())
          .replaceFirst(RegExp(r'\.\d+'), '')
          .replaceFirst('T', ' ');

  @override
  void dispose() {
    _question.dispose();
    _time.dispose();
    _json.dispose();
    for (final session in _sessions.values) {
      session.dispose();
    }
    super.dispose();
  }

  void _refresh([String? _]) {
    setState(() {
      _chart = null;
      _error = null;
      try {
        if (_importing) {
          final text = _json.text.trim();
          if (text.isEmpty) return;
          _chart = verifyChartInput(jsonDecode(text));
        } else {
          final stamp = _time.text.trim().replaceFirst(' ', 'T');
          civilTimeAt(stamp);
          if (_values.length != 6) return;
          _chart = buildChart(
            _values,
            question: _question.text,
            timestamp: stamp,
            methods: List.filled(6, '手录'),
          );
        }
      } on FormatException catch (error) {
        _error = error.source == null
            ? error.message
            : '请粘贴完整的卦案 JSON，包含开头和结尾的花括号。';
      } catch (_) {
        _error = '无法复算，请核对日期、时区和六爻记录。';
      }
    });
  }

  void _record(int value) {
    FocusScope.of(context).unfocus();
    if (_editing case final int i) {
      _values[i] = value;
      _editing = null;
    } else if (_values.length < 6) {
      _values.add(value);
    }
    _refresh();
  }

  Future<void> _chooseTime() async {
    FocusScope.of(context).unfocus();
    final stamp = _time.text.trim();
    DateTime initial;
    String seconds = ':00';
    try {
      initial = civilTimeAt(stamp);
      seconds =
          RegExp(r'^:\d\d(?:[.,]\d+)?').firstMatch(stamp.substring(16))?[0] ??
          ':00';
    } on FormatException {
      initial = DateTime.now();
    }
    // A phone with an incorrect system year can itself be outside the calendar.
    if (initial.year < 1900) initial = DateTime(1900);
    if (initial.year > 2100) initial = DateTime(2100, 12, 31);
    final day = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      helpText: '选择起卦日期',
      cancelText: '取消',
      confirmText: '下一步',
    );
    if (day == null || !mounted) return;
    // Keep the original offset, including a non-local offset or Z. Do not
    // convert the entered wall clock time to the phone's current zone.
    final zonePattern = RegExp(r'(Z|[+-]\d\d:\d\d)$');
    final zone =
        zonePattern.firstMatch(stamp)?[0] ??
        zonePattern.firstMatch(_now())![0]!;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: '起卦地时间（$zone）',
      cancelText: '取消',
      confirmText: '确定',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (!mounted || picked == null) return;
    String pad(int value) => value.toString().padLeft(2, '0');
    _time.text =
        '${day.year.toString().padLeft(4, '0')}-${pad(day.month)}-${pad(day.day)} '
        '${pad(picked.hour)}:${pad(picked.minute)}$seconds$zone';
    _refresh();
  }

  Future<void> _paste() async {
    FocusScope.of(context).unfocus();
    String? text;
    try {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } on PlatformException {
      // The system keyboard can still offer its own paste action.
    }
    if (!mounted || !_importing) return;
    if (text == null || text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('没有读到文字，请长按输入框粘贴卦案。')));
      return;
    }
    _json.text = text;
    _refresh();
  }

  Future<void> _open() async {
    final chart = _chart;
    if (_opening || chart == null) return;
    _opening = true;
    FocusScope.of(context).unfocus();
    final session = _sessions.putIfAbsent(
      jsonEncode(chart),
      ReadingSession.new,
    );
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ReadingPage(
          chart: chart,
          request: requestReading,
          session: session,
          backLabel: '录卦',
          initialTab: 0,
          autoRead: false,
        ),
      ),
    );
    _opening = false;
  }

  @override
  Widget build(BuildContext context) {
    final chart = _chart;
    return _FolioFrame(
      title: '手工录卦',
      backLabel: '卦桌',
      navigation: DefaultTabController(
        length: 2,
        initialIndex: widget.initialImport ? 1 : 0,
        child: Material(
          color: const Color(0xffe6dfce),
          child: TabBar(
            indicatorColor: _folioRed,
            labelColor: _folioRed,
            unselectedLabelColor: _folioMuted,
            dividerColor: _folioRule,
            labelStyle: _folioProse.copyWith(fontSize: 15, letterSpacing: 1.5),
            onTap: (index) {
              FocusScope.of(context).unfocus();
              _importing = index == 1;
              _refresh();
            },
            tabs: const [
              Tab(text: '手录六爻'),
              Tab(text: '导入卦案'),
            ],
          ),
        ),
      ),
      body: _FolioPaper(
        key: ValueKey(_importing),
        scrollKey: PageStorageKey('manual-$_importing'),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_importing) ..._fromJson() else ..._fromCoins(),
              if (_error case final String message)
                Semantics(
                  liveRegion: true,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      message,
                      style: _folioProse.copyWith(color: _folioRed),
                    ),
                  ),
                ),
              if (chart != null) ...[
                if (_importing) ...[
                  const SizedBox(height: 14),
                  Text(
                    (chart['占事'] as String).isEmpty
                        ? '已复算'
                        : chart['占事'] as String,
                    style: _folioSubheading,
                  ),
                  const SizedBox(height: 6),
                  _FolioHexagramPair(chart),
                ],
                if (_caseCalendar(chart) case final String date)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      date,
                      style: _folioSmall,
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
              const SizedBox(height: 14),
              FilledButton(
                key: const ValueKey('manual-open'),
                style: _folioButtonStyle(filled: true),
                onPressed:
                    chart == null ||
                        _invalidQuestion ||
                        (!_importing && _editing != null)
                    ? null
                    : _open,
                child: Text(
                  _editing != null && !_importing
                      ? '选一个分数，完成修改'
                      : _invalidQuestion
                      ? '请填写问题或留空'
                      : chart != null
                      ? '查看卦盘'
                      : _importing
                      ? '核对通过后可查看卦盘'
                      : _values.length < 6
                      ? '还差 ${6 - _values.length} 爻'
                      : '请先核对起卦时间',
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 9),
                child: Text(
                  '只在本机排盘，不会覆盖卦桌。想留存，打开卦盘后点「复制卦案」。',
                  style: _folioSmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _fromJson() => [
    const _FolioHeading('在本机核对六爻和日期', '粘贴以前的卦案'),
    TextField(
      key: const ValueKey('manual-json'),
      controller: _json,
      onChanged: _refresh,
      minLines: 4,
      maxLines: 6,
      autocorrect: false,
      enableSuggestions: false,
      smartQuotesType: SmartQuotesType.disabled,
      style: _folioSmall,
      decoration: _folioInput(hint: '粘贴「复制卦案」得到的完整文字（JSON）'),
    ),
    Wrap(
      alignment: WrapAlignment.spaceBetween,
      children: [
        TextButton(
          onPressed: () {
            _json.text = _json.text.trim().isEmpty
                ? '{"question":"出行谒见贵人能否得见，何时有望？",'
                      '"values":[7,8,7,7,7,7],"historicalMonth":"申","historicalDay":"丁卯"}'
                : '';
            _refresh();
          },
          child: Text(_json.text.trim().isEmpty ? '试用古例' : '清空'),
        ),
        TextButton.icon(
          onPressed: _paste,
          icon: const Icon(Icons.content_paste_outlined, size: 17),
          label: const Text('从剪贴板粘贴'),
        ),
      ],
    ),
    if (_json.text.trim().isEmpty)
      const Text(
        '没有卦案？点「试用古例」看一份示例。古例从初爻写到上爻，缺少的月建或日辰可省略。',
        style: _folioSmall,
      ),
  ];

  List<Widget> _fromCoins() {
    final slot = _editing ?? _values.length;
    final title = _editing != null
        ? '改录${lineNames[slot]}'
        : slot == 6
        ? '六爻已齐'
        : '录入${lineNames[slot]}';
    return [
      Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(title, style: _folioSubheading),
            ),
          ),
          Text('${_values.length} / 6', style: _folioSmall),
          const SizedBox(width: 8),
          TextButton(
            onPressed: _values.isEmpty
                ? null
                : () {
                    if (_editing != null) {
                      setState(() => _editing = null);
                    } else {
                      _values.removeLast();
                      _refresh();
                    }
                  },
            child: Text(_editing == null ? '撤回' : '取消'),
          ),
        ],
      ),
      _FolioRules(
        bottom: true,
        child: Row(
          children: [
            for (var i = 0; i < 6; i++)
              Expanded(child: _position(i, slot == i)),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (_chart != null && slot == 6)
        _FolioHexagramPair(_chart!)
      else
        Row(
          children: [
            for (var v = 6; v <= 9; v++) Expanded(child: _choice(v, slot < 6)),
          ],
        ),
      Padding(
        padding: const EdgeInsets.only(top: 9, bottom: 14),
        child: Text(
          _editing != null
              ? '选新分数替换这一爻，其他爻不变。'
              : slot == 6
              ? '点上方任一爻可修改。确认后查看卦盘。'
              : slot == 0
              ? '从第一次摇卦开始。字面 2 分，背面 3 分，点三枚的总分。'
              : '字面 2 分，背面 3 分。点已录的爻可以修改。',
          style: _folioSmall,
        ),
      ),
      TextField(
        key: const ValueKey('manual-question'),
        controller: _question,
        onChanged: _refresh,
        minLines: 1,
        maxLines: 3,
        maxLength: 240,
        style: _folioProse,
        decoration: _folioInput(hint: '当时问了什么？（可留空）').copyWith(counterText: ''),
      ),
      if (questionHint(_question.text) case final String hint)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(hint, style: _folioSmall),
        ),
      Row(
        children: [
          const Expanded(child: Text('起卦时间')),
          TextButton.icon(
            key: const ValueKey('manual-pick-time'),
            onPressed: _chooseTime,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6),
            ),
            icon: const Icon(Icons.calendar_today_outlined, size: 16),
            label: const Text('选择时间'),
          ),
          TextButton(
            onPressed: () {
              _time.text = _now();
              _refresh();
            },
            child: const Text('用现在'),
          ),
        ],
      ),
      TextField(
        key: const ValueKey('manual-time'),
        controller: _time,
        onChanged: _refresh,
        autocorrect: false,
        enableSuggestions: false,
        maxLines: 2,
        minLines: 1,
        style: _folioProse.copyWith(fontSize: 15),
        decoration: _folioInput(hint: '2026-02-04 04:03:00+08:00'),
      ),
      const Padding(
        padding: EdgeInsets.only(top: 6),
        child: Text(
          '按起卦地时间填写（1900–2100 年）。末尾是时区，北京时间为 +08:00。',
          style: _folioSmall,
        ),
      ),
    ];
  }

  Widget _position(int i, bool selected) {
    final value = i < _values.length ? _values[i] : null;
    final moving = value == 6 || value == 9;
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? const Color(0x168b4234) : Colors.transparent,
        child: InkWell(
          key: ValueKey('manual-position-$i'),
          onTap: value == null ? null : () => setState(() => _editing = i),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                Text(
                  lineNames[i],
                  style: _folioSmall.copyWith(
                    color: selected ? _folioRed : null,
                  ),
                ),
                const SizedBox(height: 7),
                SizedBox(
                  width: 26,
                  height: 4,
                  child: value == null
                      ? const Divider(height: 1, color: _folioRule)
                      : _YaoStroke(yang: value.isOdd, moving: moving),
                ),
                Text(
                  value?.toString() ?? (selected ? '·' : ' '),
                  style: _folioProse.copyWith(
                    color: moving || selected ? _folioRed : _folioInk,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _choice(int value, bool enabled) {
    final moving = value == 6 || value == 9;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: OutlinedButton(
        key: ValueKey('manual-value-$value'),
        onPressed: enabled ? () => _record(value) : null,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 1),
          foregroundColor: moving ? _folioRed : _folioGreen,
          backgroundColor: _folioFieldColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
          side: _folioBorder,
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: const TextStyle(
                fontSize: 23,
                fontFamily: 'serif',
                fontWeight: FontWeight.w600,
              ),
            ),
            Semantics(
              label: '${value - 6} 枚背面，${9 - value} 枚字面',
              excludeSemantics: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [for (int i = 0; i < 3; i++) _coin(i < value - 6)],
                ),
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${lineTypes[value - 6]} · ${moving ? '动' : '静'}',
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _coin(bool back) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 1, vertical: 3),
    alignment: Alignment.center,
    width: 18,
    height: 18,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: back ? _folioGreen : const Color(0xffecdfbd),
      border: Border.all(
        color: back ? _folioGreen : const Color(0xffaa8e56),
        width: .7,
      ),
    ),
    child: Text(
      back ? '背' : '字',
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontSize: 11,
        color: back ? _folioFieldColor : _folioInk,
        height: 1.1,
      ),
    ),
  );
}
