part of 'reading.dart';

String _caseName(Map<String, Object?> chart) => switch (chart['之卦']) {
  final String changed => '${chart['本卦']} 之 $changed',
  _ => chart['本卦'] as String,
};

String? _caseCalendar(Map<String, Object?> chart) {
  final values = [
    if (chart['年柱'] case final String year) '$year年',
    if (chart['月建'] case final String month) '$month月',
    if (chart['日辰'] case final String day) '$day日',
  ];
  return values.isEmpty ? null : values.join();
}

String _positionName(Map<String, Object?> row) {
  const positions = ['初', '二', '三', '四', '五', '上'];
  final position = row['爻位'] as int;
  final polarity = (row['爻值'] as int).isOdd ? '九' : '六';
  final name = positions[position - 1];
  return position == 1 || position == 6 ? '$name$polarity' : '$polarity$name';
}

String _lineFacts(Map line) => '${line['六亲']}${line['干支']}${line['五行']}';

String _timeLabel(List<Map<String, Object?>> rows) {
  if (rows.every((row) => row['方式'] == '手录')) return '手录起卦时间';
  if (rows.every(
    (row) => row['钱面'] is List && (row['方式'] == '手动' || row['方式'] == '自动'),
  )) {
    return '首掷时间';
  }
  // Imported records can have a timestamp without any casting method.
  return '起卦时间';
}

List<Widget> _chartFolio(
  Map<String, Object?> chart,
  List<Map<String, Object?>> rows,
  VoidCallback onCopy, {
  int? initialPosition,
}) {
  final moving = [
    for (final row in rows)
      if (row['动'] == true) row['爻名'] as String,
  ];
  final movement = switch (moving.length) {
    0 => '六爻的阴阳都不变',
    6 => '六爻都动',
    _ => '动爻 ${moving.length} 处（${moving.join('、')}）',
  };
  final timeLabel = _timeLabel(rows);
  return [
    _FolioHexagramPair(chart),
    _FolioCalendar(chart, timeLabel),
    Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          children: [
            Semantics(
              header: true,
              child: const Text('六爻排盘', style: _folioSubheading),
            ),
            Text('${chart['卦宫']} · ${chart['宫序']}', style: _folioSmall),
          ],
        ),
        Builder(
          builder: (context) => TextButton.icon(
            key: const ValueKey('folio-chart-help'),
            onPressed: () => _showChartHelp(context, chart, rows.first),
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            icon: const Icon(Icons.help_outline, size: 17),
            label: const Text('卦盘怎么看'),
          ),
        ),
      ],
    ),
    Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text('$movement。点一行看详情。', style: _folioSmall),
    ),
    _FolioChartTable(rows, initialPosition),
    if (chart['动变三合候选'] case final List groups)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          '动变三合  ${groups.join('。')}。成局与否仍需结合月日与各爻强弱判断。',
          style: _folioSmall,
        ),
      ),
    _FolioDisclosure(
      key: const ValueKey('folio-chart-rules'),
      heading: '本机排盘依据',
      children: [
        if (chart['起卦时刻'] case final String stamp) ...[
          Text('$timeLabel  $stamp', style: _folioSmall),
          if (chart['历法'] case final String calendar)
            Text('$calendar。', style: _folioProse),
        ] else
          const Text('原案未记公历时刻。月建、日辰按原案所记，缺项不补。', style: _folioProse),
        const SizedBox(height: 8),
        const Text(
          '三钱法按字二背三相加。6 为老阴，变阳。9 为老阳，变阴。7 为少阳，8 为少阴，阴阳不变。',
          style: _folioProse,
        ),
        if (rows.first['钱面'] == null)
          const Text('原案记了爻值，未记各枚钱的字背。', style: _folioSmall),
      ],
    ),
    Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(chart['占事'] == '' ? '可导入复算' : '含原问，可导入复算', style: _folioSmall),
          OutlinedButton.icon(
            style: _folioButtonStyle(filled: false),
            onPressed: onCopy,
            icon: const Icon(Icons.copy_outlined, size: 17),
            label: const Text('复制卦案'),
          ),
        ],
      ),
    ),
  ];
}

void _showChartHelp(
  BuildContext context,
  Map<String, Object?> chart,
  Map<String, Object?> first,
) {
  final yang = (first['爻值'] as int).isOdd;
  final name = _positionName(first);
  final host = lineNames[(chart['世爻'] as int) - 1];
  final guest = lineNames[(chart['应爻'] as int) - 1];
  final change = switch (chart['之卦']) {
    final String name => '爻值为 6 或 9 的是动爻。把这些爻的阴阳互换，就得到之卦「$name」。',
    _ => '这卦没有动爻，只列本卦。',
  };
  final notes = [
    ('从下往上读', '每一行叫一爻。第一爻在最下方，叫初爻。最上方是上爻。整线是阳，断线是阴。'),
    (
      '试读「$name ${first['爻值']}」',
      '「初」是位置，${yang ? '「九」指阳爻' : '「六」指阴爻'}。'
          '旁边的 ${first['爻值']} 是爻值，表示${first['爻象']}。'
          '点开这一行可以核对原始记录。',
    ),
    ('本卦与之卦', '六爻按原样排成「${chart['本卦']}」，叫本卦。$change'),
    ('世应', '世在$host，通常代表问卦的人。应在$guest，可指对方或外部情形。'),
    (
      '六亲纳甲',
      '看初爻的「${_lineFacts(first)}」。${first['六亲']}是六亲中的一类，'
          '${first['干支']}是干支，地支${first['地支']}属${first['五行']}。'
          '六亲的具体含义要结合所问的事。',
    ),
    ('化与伏', '化指动爻变化后的同位爻。若本卦缺某类六亲，就从本宫首卦找出，标为伏神。同一行的本爻叫飞神。'),
    ('月建与日辰', '月建按交节时间定月，日辰是起卦当天的干支。点开一行，可核对有记录的月、日与这爻的生克关系。'),
    ('空与破', '空指旬空，即日辰所在一旬（十天）里没排到的两个地支。破指月破，即与当月地支相冲。标记只属于紧邻的那一爻。'),
    ('六神', '按日干从初爻往上排，帮助理解卦象，不能单独定吉凶。'),
  ];
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: _folioCream,
    builder: (context) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(child: Text('卦盘怎么看', style: _folioSubheading)),
                IconButton(
                  tooltip: '关闭说明',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Divider(height: 1, color: _folioRule),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (term, explanation) in notes)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text.rich(
                          TextSpan(
                            style: _folioProse,
                            children: [
                              TextSpan(
                                text: '$term　',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: _folioGreen,
                                ),
                              ),
                              TextSpan(text: explanation),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _FolioHexagramPair extends StatelessWidget {
  const _FolioHexagramPair(this.chart);
  final Map<String, Object?> chart;

  @override
  Widget build(BuildContext context) {
    final base = chart['本卦码'] as int;
    final changed = chart['之卦码'] as int?;
    final movingMask = base ^ (changed ?? base);
    final before = _FolioHexagram(
      name: chart['本卦'] as String,
      label: '本卦',
      relation: chart['卦性'] as String?,
      mask: base,
      movingMask: movingMask,
    );
    final after = changed == null
        ? const Text('六爻安静', textAlign: TextAlign.center, style: _folioSmall)
        : _FolioHexagram(
            name: chart['之卦'] as String,
            label: '之卦',
            relation: chart['之卦卦性'] as String?,
            mask: changed,
            movingMask: movingMask,
          );
    return _FolioRules(
      bottom: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: LayoutBuilder(
          builder: (context, size) {
            if (size.maxWidth <
                25 + 8 * MediaQuery.textScalerOf(context).scale(17)) {
              return Column(
                children: [before, const SizedBox(height: 8), after],
              );
            }
            return Row(
              children: [
                Expanded(child: before),
                if (changed != null)
                  const Icon(
                    Icons.arrow_forward,
                    size: 19,
                    color: Color(0xff957d53),
                  ),
                Expanded(child: after),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FolioHexagram extends StatelessWidget {
  const _FolioHexagram({
    required this.name,
    required this.label,
    required this.mask,
    required this.movingMask,
    this.relation,
  });
  final String name;
  final String label;
  final int mask, movingMask;
  final String? relation;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width <= 355;
    final bars = SizedBox(
      width: narrow ? 32 : 38,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 5; i >= 0; i--)
            Padding(
              padding: EdgeInsets.only(bottom: i == 0 ? 0 : 3.3),
              child: _YaoStroke(
                yang: mask & (1 << i) != 0,
                moving: movingMask & (1 << i) != 0,
              ),
            ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        final scaled = MediaQuery.textScalerOf(context).scale(narrow ? 17 : 19);
        final vertical = bounds.maxWidth < scaled * 4 + (narrow ? 40 : 50);
        final labels = Column(
          crossAxisAlignment: vertical
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            Text([label, ?relation].join(' · '), style: _folioSmall),
            Text(
              name,
              style: _folioSubheading.copyWith(fontSize: narrow ? 17 : 19),
            ),
          ],
        );
        if (vertical) {
          return Column(children: [bars, const SizedBox(height: 5), labels]);
        }
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            bars,
            SizedBox(width: narrow ? 8 : 12),
            Flexible(child: labels),
          ],
        );
      },
    );
  }
}

class _YaoStroke extends StatelessWidget {
  const _YaoStroke({required this.yang, required this.moving});
  final bool yang, moving;

  @override
  Widget build(BuildContext context) {
    final bar = ColoredBox(color: moving ? _folioRed : _folioGreen);
    return SizedBox(
      height: 3.5,
      width: double.infinity,
      child: yang
          ? bar
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: bar),
                const SizedBox(width: 6),
                Expanded(child: bar),
              ],
            ),
    );
  }
}

final _folioTimestamp = RegExp(
  r'^(\d{4})-(\d\d)-(\d\d)[T ](\d\d:\d\d(?::\d\d)?)(?:[.,]\d+)?(Z|[+-]\d\d:\d\d)$',
);

class _FolioCalendar extends StatelessWidget {
  const _FolioCalendar(this.chart, this.timeLabel);
  final Map<String, Object?> chart;
  final String timeLabel;

  @override
  Widget build(BuildContext context) {
    final stamp = chart['起卦时刻'] as String?;
    final match = stamp == null ? null : _folioTimestamp.firstMatch(stamp);
    final date = match == null
        ? stamp
        : '${match[1]}年${int.parse(match[2]!)}月${int.parse(match[3]!)}日  ${match[4]}';
    final zone = switch (match?[5]) {
      '+08:00' => '东八区',
      'Z' || '+00:00' || '-00:00' => 'UTC',
      final String offset => 'UTC$offset',
      _ => null,
    };
    final fields = {
      '年柱': chart['年柱'],
      '月建': chart['月建'],
      '日辰': chart['日辰'],
      '旬空': (chart['旬空'] as List?)?.join(),
      '月破': chart['月破'],
    };
    return DecoratedBox(
      decoration: const BoxDecoration(border: Border(bottom: _folioBorder)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                children: [
                  if (date != null)
                    Text('$timeLabel  $date', style: _folioSmall)
                  else
                    Text(switch ((chart['月建'], chart['日辰'])) {
                      (null, null) => '原案未记月建和日辰',
                      (null, _) => '原案只记日辰，月建和月破留空',
                      (_, null) => '原案只记月建，日辰、旬空和六神留空',
                      _ => '按原案月日排盘，未记公历时刻',
                    }, style: _folioSmall),
                  if (zone != null) Text(zone, style: _folioSmall),
                ],
              ),
            ),
            LayoutBuilder(
              builder: (context, size) {
                final fit =
                    (size.maxWidth /
                            (MediaQuery.textScalerOf(context).scale(17) * 2 +
                                6))
                        .floor();
                final columns = fit >= 5 ? 5 : fit.clamp(1, 3);
                return Wrap(
                  runSpacing: 6,
                  children: [
                    for (final (index, field) in fields.entries.indexed)
                      Container(
                        width:
                            size.maxWidth /
                            (columns == 3 && index >= 3 ? 2 : columns),
                        decoration: BoxDecoration(
                          border: index % columns == 0
                              ? null
                              : const Border(
                                  left: BorderSide(color: Color(0xffc8beaa)),
                                ),
                        ),
                        child: Column(
                          children: [
                            Text(field.key, style: _folioSmall),
                            Text(
                              field.value?.toString() ?? '—',
                              style: _folioProse.copyWith(
                                fontSize: 17,
                                height: 1.45,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _FolioChartTable extends StatefulWidget {
  const _FolioChartTable(this.rows, this.initialPosition);
  final int? initialPosition;
  final List<Map<String, Object?>> rows;
  @override
  State<_FolioChartTable> createState() => _FolioChartTableState();
}

class _FolioChartTableState extends State<_FolioChartTable> {
  static const _storageId = ValueKey('folio-chart-expanded-position');
  final _anchors = List.generate(6, (_) => GlobalKey());
  int? _selection;

  @override
  void initState() {
    super.initState();
    final position = widget.initialPosition;
    if (position != null && position >= 1 && position <= 6) {
      _selection = position;
      _reveal(position, immediate: true);
    }
  }

  void _select(int position) {
    setState(() => _selection = position);
    _reveal(position);
  }

  void _reveal(int position, {bool immediate = false}) {
    PageStorage.maybeOf(context)
        ?.writeState(context, position, identifier: _storageId);
    if (position == 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _selection != position) return;
      final target = _anchors[position - 1].currentContext;
      if (target == null) return;
      Scrollable.ensureVisible(
        target,
        curve: Curves.easeOutCubic,
        duration: immediate || MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected =
        _selection ??
        PageStorage.maybeOf(context)
            ?.readState(context, identifier: _storageId);
    return LayoutBuilder(
      builder: (context, size) {
        final font = size.maxWidth < 310 ? 13.0 : 14.0;
        final stacked =
            size.maxWidth - 18 <
            20 * MediaQuery.textScalerOf(context).scale(font);
        return Semantics(
          label: '六爻排盘，自上爻至初爻',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                color: _folioGreen,
                child: DefaultTextStyle(
                  style: _folioProse.copyWith(
                    fontSize: 13,
                    color: _folioHeaderInk,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                  child: stacked
                      ? const Text('上爻至初爻')
                      : const _ChartColumns([
                          Text('爻位'),
                          Text('六神'),
                          Text('六亲纳甲'),
                          Text('世应'),
                          Text('变爻 · 伏神'),
                        ]),
                ),
              ),
              for (final row in widget.rows.reversed)
                KeyedSubtree(
                  key: _anchors[(row['爻位'] as int) - 1],
                  child: _LineInspection(
                    key: ValueKey('folio-chart-detail-${row['爻位']}'),
                    row: row,
                    open: selected == row['爻位'],
                    select: _select,
                    font: font,
                    stacked: stacked,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ChartColumns extends StatelessWidget {
  const _ChartColumns(this.fields);
  final List<Widget> fields;

  static const _widths = [15, 10, 26, 10, 39];

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (index, field) in fields.indexed)
        Expanded(
          flex: _widths[index],
          child: Center(child: field),
        ),
      const SizedBox(width: 18),
    ],
  );
}

List<String> _lineFlags(Map row, String kind) {
  final facts = row['$kind月日'] as Map?;
  return [
    if (kind == '本爻' ? row['旬空'] == true : facts?['旬空'] == true) '旬空',
    if (kind == '本爻'
        ? row['月破'] == true
        : (facts?['月令'] as String?)?.startsWith('六冲') == true)
      '月破',
  ];
}

class _LineInspection extends StatelessWidget {
  const _LineInspection({
    super.key,
    required this.row,
    required this.open,
    required this.select,
    required this.font,
    required this.stacked,
  });
  final Map<String, Object?> row;
  final bool open, stacked;
  final double font;
  final ValueChanged<int> select;

  @override
  Widget build(BuildContext context) {
    final position = row['爻位'] as int;
    final moving = row['动'] == true;
    final role = row['世应'] as String?;
    final spirit = row['六神'] as String?;
    final cell = _folioProse.copyWith(fontSize: font, height: 1.42);
    final strong = cell.copyWith(
      fontWeight: FontWeight.w600,
      color: moving ? _folioRed : _folioInk,
    );
    final name = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            text: _positionName(row),
            style: strong,
            children: [
              TextSpan(
                text: " ${row['爻值']}",
                style: _folioSmall.copyWith(
                  fontSize: font - 2,
                  color: strong.color,
                ),
              ),
            ],
          ),
          key: ValueKey("folio-chart-line-$position"),
        ),
        const SizedBox(height: 3),
        SizedBox(
          width: 32,
          child: _YaoStroke(yang: (row['爻值'] as int).isOdd, moving: moving),
        ),
      ],
    );
    final seal = role == null
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: role == '世' ? _folioGreen : null,
              border: Border.all(color: _folioGreen),
              borderRadius: BorderRadius.circular(2),
            ),
            child: Text(
              role,
              style: cell.copyWith(
                color: role == '世' ? _folioHeaderInk : _folioGreen,
                fontWeight: FontWeight.bold,
              ),
            ),
          );
    final flags = _lineFlags(row, '本爻');
    final original = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(_lineFacts(row), style: cell),
        if (flags.isNotEmpty)
          Text(
            flags.join(' · '),
            style: _folioSmall.copyWith(
              color: _folioRed,
              fontSize: font - 1,
              height: 1.3,
            ),
          ),
      ],
    );
    final additions = [
      for (final kind in ['变爻', '伏神'])
        if (row[kind] case final Map entry)
          Text.rich(
            TextSpan(
              style: cell.copyWith(
                color: kind == '变爻' ? _folioRed : _folioGreen,
                fontWeight: kind == '变爻' ? FontWeight.w600 : null,
              ),
              children: [
                TextSpan(
                  text: kind == '变爻' ? '化' : '伏',
                  style: TextStyle(fontSize: font - 1),
                ),
                TextSpan(text: _lineFacts(entry)),
                for (final flag in _lineFlags(row, kind))
                  TextSpan(
                    text: flag[1],
                    style: _folioSmall.copyWith(
                      color: _folioRed,
                      fontSize: font - 2,
                      height: 1.3,
                    ),
                  ),
              ],
            ),
          ),
    ];
    final toggle = Icon(
      open ? Icons.expand_less : Icons.expand_more,
      color: _folioMuted,
      size: 17,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: open
            ? const Color(0x12374c47)
            : moving
            ? const Color(0x098b4234)
            : null,
        border: const Border(bottom: BorderSide(color: Color(0x73ad9d81))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            label: [
              '${row['爻名']}，${row['爻象']}${moving ? '发动' : '安静'}，爻值${row['爻值']}',
              ?spirit,
              _lineFacts(row),
              ?role,
              ...flags,
              for (final kind in ['变爻', '伏神'])
                if (row[kind] case final Map entry) ...[
                  '$kind${_lineFacts(entry)}',
                  ..._lineFlags(row, kind),
                ],
            ].join('，'),
            onTap: () => select(open ? 0 : position),
            excludeSemantics: true,
            child: InkWell(
              onTap: () => select(open ? 0 : position),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: stacked
                      ? Row(
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 12,
                                runSpacing: 3,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  name,
                                  if (spirit != null) Text(spirit, style: cell),
                                  ?seal,
                                  original,
                                  ...additions,
                                ],
                              ),
                            ),
                            toggle,
                          ],
                        )
                      : Stack(
                          alignment: Alignment.centerRight,
                          children: [
                            _ChartColumns([
                              name,
                              Text(spirit ?? '—', style: cell),
                              original,
                              seal ?? const SizedBox.shrink(),
                              if (additions.isEmpty)
                                const Text(
                                  '—',
                                  style: TextStyle(
                                    color: _folioRule,
                                    fontSize: 12,
                                  ),
                                )
                              else
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: additions,
                                ),
                            ]),
                            toggle,
                          ],
                        ),
                ),
              ),
            ),
          ),
          if (open) _LineFactsPanel(row, select),
        ],
      ),
    );
  }
}

class _LineFactsPanel extends StatelessWidget {
  const _LineFactsPanel(this.row, this.select);
  final Map<String, Object?> row;
  final ValueChanged<int> select;

  @override
  Widget build(BuildContext context) {
    final position = row['爻位'] as int;
    final moving = row['动'] == true;
    final yang = (row['爻值'] as int).isOdd;
    final change = moving ? (yang ? '阳变阴' : '阴变阳') : (yang ? '阳爻不变' : '阴爻不变');
    final changed = row['变爻'] as Map?;
    final hidden = row['伏神'] as Map?;

    Widget facts(String kind, Map target, List<String> reasons) {
      final calendar = row['$kind月日'] as Map?;
      final clauses = [
        ...reasons,
        if (calendar?['月令'] case final String relation)
          _calendarPremise('月令', kind, relation),
        if (calendar?['日辰'] case final String relation)
          _calendarPremise('日辰', kind, relation),
        if (calendar?['日冲提要'] case final String prompt) prompt,
      ];
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 9,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '$kind · ${_lineFacts(target)}',
                  style: _folioProse.copyWith(
                    fontSize: 15,
                    height: 1.55,
                    fontWeight: FontWeight.w600,
                    color: kind == '变爻' ? _folioRed : _folioGreen,
                  ),
                ),
                for (final flag in _lineFlags(row, kind))
                  Text(flag, style: _folioSmall.copyWith(color: _folioRed)),
              ],
            ),
            if (clauses.isNotEmpty)
              Text(
                '${clauses.join('，')}。',
                style: _folioProse.copyWith(fontSize: 14, height: 1.55),
              ),
          ],
        ),
      );
    }

    Widget direction(int other) {
      if (other < 1 || other > 6) return const SizedBox.shrink();
      final up = other > position;
      final label = const ['初爻', '二爻', '三爻', '四爻', '五爻', '上爻'][other - 1];
      return TextButton.icon(
        key: ValueKey('folio-chart-go-$other'),
        style: TextButton.styleFrom(padding: EdgeInsets.zero),
        onPressed: () => select(other),
        icon: Icon(up ? Icons.arrow_upward : Icons.arrow_downward, size: 16),
        label: Text(label),
      );
    }

    return Padding(
      key: ValueKey('folio-chart-expanded-$position'),
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(height: 1, color: _folioRule),
          const SizedBox(height: 9),
          facts('本爻', row, ['${row['爻象']}${moving ? '发动' : '安静'}，$change']),
          if (changed != null)
            facts('变爻', changed, [
              if (changed['回头'] case final String effect)
                '回头$effect（变爻$effect本爻）',
              if (row['同位动变'] case final List relations)
                ...relations.cast<String>(),
            ]),
          if (hidden != null)
            facts('伏神', hidden, [
              _elementDirections(
                '飞神',
                row['五行'] as String,
                '伏神',
                hidden['五行'] as String,
              ),
            ]),
          if (row['钱面'] case final List coins)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                "${row['方式'] ?? '投掷'} · ${coins.join('、')} · 字二背三，共 ${row['爻值']}",
                style: _folioSmall,
              ),
            ),
          const Divider(height: 1, color: _folioRule),
          Row(
            children: [
              Expanded(child: direction(position + 1)),
              Expanded(
                child: TextButton(
                  key: const ValueKey('folio-chart-collapse'),
                  onPressed: () => select(0),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  child: const Text('收起'),
                ),
              ),
              Expanded(child: direction(position - 1)),
            ],
          ),
        ],
      ),
    );
  }
}

// Bottom-up line masks in the received (King Wen) order.
const _classicOrder = [
  63,
  0,
  17,
  34,
  23,
  58,
  2,
  16,
  55,
  59,
  7,
  56,
  61,
  47,
  4,
  8,
  25,
  38,
  3,
  48,
  41,
  37,
  32,
  1,
  57,
  39,
  33,
  30,
  18,
  45,
  28,
  14,
  60,
  15,
  40,
  5,
  53,
  43,
  20,
  10,
  35,
  49,
  31,
  62,
  24,
  6,
  26,
  22,
  29,
  46,
  9,
  36,
  52,
  11,
  13,
  44,
  54,
  27,
  50,
  19,
  51,
  12,
  21,
  42,
];

String _chineseNumber(int number) {
  const units = '零一二三四五六七八九';
  if (number < 10) return units[number];
  final tens = number ~/ 10;
  final ones = number % 10;
  return '${tens == 1 ? '' : units[tens]}十${ones == 0 ? '' : units[ones]}';
}

class _ClassicFolio extends StatelessWidget {
  const _ClassicFolio({
    required this.chart,
    required this.rows,
    required this.text,
  });

  final Map<String, Object?> chart;
  final List<Map<String, Object?>> rows;
  final Map<String, dynamic> text;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _entry(
        chart['本卦'] as String,
        chart['本卦码'] as int,
        '本卦',
        'base',
        moving: {
          for (final row in rows)
            if (row['动'] == true) (row['爻位'] as int) - 1,
        },
      ),
      if (chart['之卦'] case final String changed) ...[
        const SizedBox(height: 14),
        _entry(changed, chart['之卦码'] as int, '之卦', 'changed'),
      ],
    ],
  );

  Widget _entry(
    String name,
    int mask,
    String label,
    String id, {
    Set<int> moving = const {},
  }) {
    final entry = text[name] as Map?;
    final lines =
        (entry?['lines'] as List?)?.cast<String>() ?? const <String>[];
    final selected = [
      for (final (index, line) in lines.indexed)
        if (moving.contains(index)) line,
    ];
    final remaining = [
      for (final (index, line) in lines.indexed)
        if (!moving.contains(index)) line,
    ];
    final order = _classicOrder.indexOf(mask) + 1;
    final shortName = mask % 9 == 0 ? name[0] : name.substring(2);
    return _FolioRules(
      doubleTop: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FolioSectionTitle(
            name,
            detail: '$label · 第${_chineseNumber(order)}卦',
            spaceAbove: 12,
          ),
          if (entry == null) const Text('暂缺此卦经文'),
          if (entry?['judgment'] case final String judgment)
            _FolioPassage(rubric: '卦辞', paragraphs: [judgment]),
          if (selected.isNotEmpty)
            _FolioPassage(rubric: '动爻', paragraphs: selected),
          if (remaining.isNotEmpty)
            SizedBox(
              width: double.infinity,
              child: _FolioDisclosure(
                key: ValueKey('classic-lines-$id'),
                heading: selected.isEmpty
                    ? '全卦六爻'
                    : '其余${_chineseNumber(remaining.length)}爻',
                children: [
                  for (final (index, line) in remaining.indexed)
                    Padding(
                      padding: EdgeInsets.only(top: index == 0 ? 0 : 6),
                      child: Text(line),
                    ),
                ],
              ),
            ),
          if (entry?['source'] case final String source)
            _ClassicSource(
              key: ValueKey('classic-source-$id'),
              name: shortName,
              url: source,
            ),
        ],
      ),
    );
  }
}

class _ClassicSource extends StatelessWidget {
  const _ClassicSource({super.key, required this.name, required this.url});

  final String name;
  final String url;

  Future<void> _open(BuildContext context) async {
    try {
      await localStorage.invokeMethod<void>('openClassicSource', url);
    } on PlatformException {
      if (context.mounted) _showSource(context);
    } on MissingPluginException {
      if (context.mounted) _showSource(context);
    }
  }

  Future<void> _showSource(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('《周易》$name篇'),
      content: SelectableText(url),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('返回'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: TextButton(
      onPressed: () => _open(context),
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: const Size(48, 44),
        foregroundColor: _folioGreen,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              '底本 ·《周易》$name篇',
              style: _folioSmall.copyWith(
                fontSize: 13,
                color: _folioGreen,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
          const SizedBox(width: 3),
          const Icon(Icons.open_in_new, size: 12),
        ],
      ),
    ),
  );
}
