part of 'tabletop.dart';

const _wood = AssetImage('assets/tabletop/wood.jpg');
const _shell = AssetImage('assets/tabletop/shell.png');
const _character = AssetImage('assets/tabletop/coin_character.png');
const _back = AssetImage('assets/tabletop/coin_back.png');

const _deskBackground = Color(0xff151e1c);
const _paper = Color(0xfff1e5c9);
const _gold = Color(0xffe0bd82);
const _dim = Color(0xffb6b6a9);
const _hairline = Color(0x42cab886);
const _serif = 'serif';
const _lineNames = ['初爻', '二爻', '三爻', '四爻', '五爻', '上爻'];
const _numerals = ['一', '二', '三', '四', '五', '六'];
const _lineTypes = ['老阴', '少阳', '少阴', '老阳'];

bool _isMoving(CastResult line) => line.value == 6 || line.value == 9;
String _coinFaces(CastResult line, [String separator = '']) =>
    line.coins.map((back) => back ? '背' : '字').join(separator);

enum _DeskPhase {
  idle('待摇'),
  load('装钱'),
  shake('摇钱'),
  pour('倒钱'),
  land('钱落');

  const _DeskPhase(this.label);
  final String label;
}

class _DeskHeader extends StatelessWidget {
  const _DeskHeader({
    required this.inset,
    required this.height,
    required this.muted,
    required this.onMute,
    required this.onScene,
    required this.onModel,
  });

  final double inset;
  final double height;
  final bool muted;
  final VoidCallback? onMute;
  final VoidCallback? onScene;
  final VoidCallback? onModel;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final scaled = MediaQuery.textScalerOf(context).scale(12);
    final iconsOnly = width < 400 || scaled > 15;
    final divider = Container(
      width: 1,
      height: 16,
      color: _hairline,
      margin: const EdgeInsets.symmetric(horizontal: 5),
    );
    return Container(
      height: height,
      padding: EdgeInsetsDirectional.only(start: inset, end: inset - 4),
      color: const Color(0xff192320),
      foregroundDecoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _hairline)),
      ),
      child: Row(
        children: [
          if (width >= 300 && (width >= 360 || scaled <= 18)) ...[
            const _DeskSeal(),
            const SizedBox(width: 10),
          ],
          const Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '文王卦案',
                  style: TextStyle(
                    fontFamily: _serif,
                    color: _paper,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 2.4,
                  ),
                ),
              ),
            ),
          ),
          _DeskToggle(
            label: muted ? '打开声音' : '关闭声音',
            text: iconsOnly
                ? null
                : muted
                ? '静音'
                : '有声',
            icon: SanqingBell(
              muted: muted,
              size: iconsOnly ? 24 : 22,
              color: muted ? _dim : _gold,
            ),
            toggled: !muted,
            onTap: onMute,
          ),
          divider,
          _DeskToggle(
            label: '换案景',
            text: iconsOnly ? null : '换案景',
            icon: const Icon(
              Icons.photo_library_outlined,
              size: 19,
              color: _gold,
            ),
            toggled: null,
            onTap: onScene,
          ),
          divider,
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 72, maxWidth: 92),
            child: _DeskToggle(
              key: const ValueKey('desk-model-settings'),
              label: '模型设置',
              text: '模型',
              icon: const Icon(Icons.tune, size: 20, color: _gold),
              toggled: null,
              onTap: onModel,
            ),
          ),
        ],
      ),
    );
  }
}

class _DeskToggle extends StatelessWidget {
  const _DeskToggle({
    super.key,
    required this.label,
    required this.text,
    required this.icon,
    required this.toggled,
    required this.onTap,
  });

  final String label;
  final String? text;
  final Widget icon;
  final bool? toggled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = toggled == false || onTap == null ? _dim : _paper;
    return Semantics(
      label: label,
      button: true,
      enabled: onTap != null,
      toggled: toggled,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Opacity(opacity: onTap == null ? .45 : 1, child: icon),
                    if (text case final String name) ...[
                      const SizedBox(width: 5),
                      Text(name, style: TextStyle(color: color, fontSize: 13)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DeskSeal extends StatelessWidget {
  const _DeskSeal();

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: -.037,
    child: Container(
      width: 31,
      height: 30,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xffc8745c), width: .8),
        color: const Color(0xffa14330),
        borderRadius: BorderRadius.circular(3),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(1.5),
          border: Border.all(color: const Color(0xc9f3c59d), width: .7),
        ),
        child: const Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '六爻',
              style: TextStyle(
                fontFamily: _serif,
                fontSize: 11,
                color: Color(0xffffe7c9),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _DeskStage extends StatelessWidget {
  const _DeskStage({
    required this.frame,
    required this.height,
    required this.questionHeight,
    required this.inset,
    required this.question,
    required this.onQuestion,
    required this.editable,
    required this.style,
    required this.phase,
    required this.pose,
    required this.grip,
    required this.previous,
    required this.toss,
    required this.elapsed,
    required this.result,
    required this.complete,
  });

  final Widget Function(Widget) frame;
  final double height;
  final double questionHeight;
  final double inset;
  final String? question;
  final VoidCallback? onQuestion;
  final bool editable;
  final _DeskStyle style;
  final _DeskPhase phase;
  final RitualPose pose;
  final double grip;
  final CoinToss? previous;
  final CoinToss? toss;
  final Duration? elapsed;
  final CastResult? result;
  final bool complete;

  @override
  Widget build(BuildContext context) {
    final round = toss;
    final coins = result;
    final duration = elapsed;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final landed =
        phase == _DeskPhase.land &&
        round != null &&
        coins != null &&
        (duration == null || duration >= round.duration || reducedMotion);
    final prompt = question == null && !complete;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        frame(
          RepaintBoundary(
            key: const ValueKey('casting-scene'),
            child: SizedBox(
              height: height,
              child: ExcludeSemantics(
                child: !style.simple
                    ? _RitualScene(
                        style: style,
                        pose: reducedMotion ? RitualPose.rest : pose,
                        grip: reducedMotion
                            ? (phase == _DeskPhase.idle ? 0 : 1)
                            : grip,
                        previous: previous,
                        toss: round,
                        elapsed: reducedMotion ? null : duration,
                        reducedMotion: reducedMotion,
                      )
                    : _SimpleScene(
                        pose: pose,
                        reducedMotion: reducedMotion,
                        round: round,
                        duration: duration,
                      ),
              ),
            ),
          ),
        ),
        Container(
          height: questionHeight,
          padding: EdgeInsets.symmetric(horizontal: inset),
          decoration: const BoxDecoration(
            color: Color(0xff24312c),
            border: Border.symmetric(horizontal: BorderSide(color: _hairline)),
          ),
          child: Row(
            children: [
              if (prompt || question != null)
                Expanded(
                  child: Semantics(
                    button: true,
                    hint: prompt ? null : (editable ? '修改问题' : '查看完整问题'),
                    child: InkWell(
                      onTap: onQuestion,
                      child: Row(
                        children: [
                          if (!landed) ...[
                            const Text(
                              '问题',
                              style: TextStyle(
                                color: _gold,
                                fontSize: 12,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const _DeskDiamond(
                              size: 4,
                              color: _gold,
                              outline: true,
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: Text(
                              question ?? '写下你的问题',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: _serif,
                                color: _paper,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          if (!landed)
                            Icon(
                              editable
                                  ? Icons.edit_outlined
                                  : Icons.chevron_right,
                              size: 16,
                              color: _gold,
                            ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                const Spacer(),
              if (landed)
                Flexible(
                  flex: 1,
                  fit: FlexFit.loose,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Semantics(
                        liveRegion: true,
                        label: '落钱 ${_coinFaces(coins, '、')}',
                        excludeSemantics: true,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            '钱落 · ${_coinFaces(coins)}',
                            style: const TextStyle(fontSize: 13, color: _gold),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SimpleScene extends StatelessWidget {
  const _SimpleScene({
    this.pose = RitualPose.rest,
    this.reducedMotion = true,
    this.round,
    this.duration,
  });
  final RitualPose pose;
  final bool reducedMotion;
  final CoinToss? round;
  final Duration? duration;
  @override
  Widget build(BuildContext context) {
    final round = this.round;
    final duration = this.duration;
    return LayoutBuilder(
      builder: (context, box) => Stack(
        fit: StackFit.expand,
        children: [
          const _DeskWood(),
          Transform.translate(
            offset: Offset(
              0,
              reducedMotion ? 0 : pose.travel * box.maxHeight * .055,
            ),
            child: FractionallySizedBox(
              widthFactor: .62,
              heightFactor: .61,
              alignment: const Alignment(0, -.12),
              child: Transform.rotate(
                angle: math.pi / 2,
                child: const Image(image: _shell, fit: BoxFit.contain),
              ),
            ),
          ),
          if (round != null)
            for (final coin in round.coins)
              if (reducedMotion || duration == null || duration >= coin.offset)
                _DeskCoin(
                  coin: coin,
                  progress: reducedMotion || duration == null
                      ? 1
                      : coin.progress(duration),
                  width: box.maxWidth,
                  height: box.maxHeight,
                ),
        ],
      ),
    );
  }
}

class _DeskWood extends StatelessWidget {
  const _DeskWood();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xff281c13),
      child: Image(
        image: _wood,
        fit: BoxFit.cover,
        color: const Color(0x9919110c),
        colorBlendMode: BlendMode.srcATop,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    );
  }
}

class _DeskCoin extends StatelessWidget {
  const _DeskCoin({
    required this.coin,
    required this.progress,
    required this.width,
    required this.height,
  });

  final TossedCoin coin;
  final double progress;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final diameter = CoinToss.diameterFor(width, height) * coin.scale(progress);
    final position = coin.groundPosition(progress);
    final spin = coin.rotation(progress);
    final x = position.dx * width;
    final y = (position.dy - coin.lift(progress) - .06) * height;
    return Positioned(
      left: x - diameter / 2,
      top: y - diameter / 2,
      width: diameter,
      height: diameter,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            left: diameter * .12,
            right: diameter * .12,
            bottom: diameter * .05,
            height: diameter * .38,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [Color(0xbb080503), Color(0x00080503)],
                ),
              ),
            ),
          ),
          Transform.rotate(
            angle: coin.yaw + math.sin(spin) * .22,
            child: Transform.scale(
              scaleY: .67 * math.cos(spin).abs().clamp(.10, 1),
              child: Image(
                image: coin.visibleBack(progress) ? _back : _character,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
                color: const Color(0x1c1a1008),
                colorBlendMode: BlendMode.srcATop,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.monetization_on_outlined, color: _gold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeskLedger extends StatelessWidget {
  const _DeskLedger({
    required this.lines,
    required this.phase,
    required this.activeIndex,
    required this.headingHeight,
    required this.rowHeight,
    required this.inset,
    required this.onInspect,
    required this.focusKey,
  });
  final List<CastResult> lines;
  final _DeskPhase phase;
  final int activeIndex;
  final double headingHeight;
  final double rowHeight;
  final double inset;
  final ValueChanged<int?>? onInspect;
  final GlobalKey focusKey;

  @override
  Widget build(BuildContext context) {
    final inspect = onInspect;
    final complete = lines.length == _lineNames.length;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      child: Column(
        children: [
          SizedBox(
            height: headingHeight,
            child: Row(
              children: [
                Flexible(
                  flex: 6,
                  child: Tooltip(
                    message: '三钱怎么计分',
                    excludeFromSemantics: true,
                    child: Semantics(
                      button: true,
                      label: '查看摇卦方法和怎么看钱',
                      excludeSemantics: true,
                      enabled: inspect != null,
                      onTap: inspect == null ? null : () => inspect(null),
                      child: InkWell(
                        key: const ValueKey('coin-rules'),
                        excludeFromSemantics: true,
                        onTap: inspect == null ? null : () => inspect(null),
                        child: SizedBox.expand(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              children: [
                                Text(
                                  lines.isEmpty ? '怎么摇卦' : '三钱计分',
                                  style: const TextStyle(
                                    fontFamily: _serif,
                                    color: _paper,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.6,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.help_outline_rounded,
                                  color: _gold,
                                  size: 16,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 9,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: Text(
                      complete
                          ? '已摇完 6 次'
                          : '第${_numerals[activeIndex]}次 · ${_lineNames[activeIndex]}',
                      style: const TextStyle(
                        fontFamily: _serif,
                        color: _gold,
                        fontSize: 14,
                        letterSpacing: .7,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Flexible(
                  flex: 5,
                  child: Semantics(
                    label: '已摇 ${lines.length} 次，共六次',
                    excludeSemantics: true,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          for (int i = 0; i < 6; i++)
                            Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: _DeskDiamond(
                                size: 5,
                                color: i < lines.length
                                    ? _gold
                                    : i == lines.length
                                    ? _gold
                                    : const Color(0xff717260),
                                outline: i >= lines.length,
                              ),
                            ),
                          const SizedBox(width: 9),
                          Text(
                            '${lines.length}/6',
                            style: const TextStyle(
                              color: _paper,
                              fontSize: 13,
                              fontFeatures: [ui.FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: _hairline),
          for (var index = _lineNames.length - 1; index >= 0; index--)
            SizedBox(
              key: index == activeIndex ? focusKey : null,
              height: rowHeight,
              child: _DeskLedgerRow(
                key: ValueKey('cast-slot-${index + 1}'),
                index: index,
                current: index == activeIndex && !complete,
                line: index < lines.length ? lines[index] : null,
                phase: phase,
                onTap: inspect != null && index < lines.length
                    ? () => inspect(index)
                    : null,
              ),
            ),
          const Divider(height: 1, color: _hairline),
        ],
      ),
    );
  }
}

class _DeskLedgerRow extends StatelessWidget {
  const _DeskLedgerRow({
    super.key,
    required this.index,
    required this.current,
    required this.line,
    required this.phase,
    this.onTap,
  });

  final int index;
  final bool current;
  final CastResult? line;
  final _DeskPhase phase;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final record = line;
    final moving = record != null && _isMoving(record);
    final name = _lineNames[index];
    final type = record == null
        ? (current ? phase.label : '')
        : '${record.value} ${_lineTypes[record.value - 6]}';
    final movement = moving
        ? (record.value == 6 ? '× 动' : '○ 动')
        : (record == null ? '' : '静');
    final color = current
        ? const Color(0xfff0cf94)
        : record == null
        ? _dim
        : _paper;
    final label = record == null
        ? '$name $type'
        : '$name ${_coinFaces(record, '、')} $type ${record.value.isOdd ? '阳爻' : '阴爻'} ${moving ? '动爻' : '静爻'}';
    return Semantics(
      label: label,
      button: onTap != null,
      onTap: onTap,
      hint: onTap == null ? null : '查看此爻如何得出',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.only(left: 11, right: 4),
            decoration: BoxDecoration(
              gradient: current
                  ? const LinearGradient(
                      colors: [
                        Color(0x39efbc6e),
                        Color(0x1de8bb78),
                        Color(0x06e8bb78),
                      ],
                      stops: [0, .52, 1],
                    )
                  : null,
              border: Border(
                left: BorderSide(
                  width: 2,
                  color: current ? _gold : Colors.transparent,
                ),
                bottom: BorderSide(
                  color: index == 0
                      ? Colors.transparent
                      : const Color(0x23c4b68c),
                  width: .7,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 9,
                  child: _cell(name, color, size: 14, serif: true),
                ),
                Expanded(
                  flex: 12,
                  child: record == null
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: CustomPaint(
                            size: Size(40, 10),
                            painter: _MoneyGuides(current),
                          ),
                        )
                      : _cell(_coinFaces(record), _dim, size: 12, spacing: 1.6),
                ),
                Expanded(
                  flex: 13,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: .83,
                      child: CustomPaint(
                        size: Size.fromHeight(record == null ? 1 : 4.5),
                        painter: _LineMark(record?.value.isOdd),
                      ),
                    ),
                  ),
                ),
                Expanded(flex: 12, child: _cell(type, color, size: 13)),
                Expanded(
                  flex: 7,
                  child: _cell(
                    movement,
                    moving ? const Color(0xffffa685) : _dim,
                    size: 12,
                    trailing: true,
                  ),
                ),
                SizedBox(
                  width: 14,
                  child: record == null
                      ? null
                      : const Icon(
                          Icons.chevron_right,
                          color: Color(0xbebeb49a),
                          size: 15,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cell(
    String text,
    Color color, {
    required double size,
    bool serif = false,
    bool trailing = false,
    double spacing = .4,
  }) {
    final alignment = trailing ? Alignment.centerRight : Alignment.centerLeft;
    return Align(
      alignment: alignment,
      child: FittedBox(
        alignment: alignment,
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          maxLines: 1,
          style: TextStyle(
            fontFamily: serif ? _serif : null,
            fontSize: size,
            color: color,
            letterSpacing: spacing,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _MoneyGuides extends CustomPainter {
  const _MoneyGuides(this.active);
  final bool active;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..color = active ? const Color(0xb9e0bd82) : const Color(0x44818878);
    for (var i = 0; i < 3; i++) {
      final c = Offset(size.width * (i + .5) / 3, size.height / 2);
      canvas.drawCircle(c, 4.2, paint);
      if (active) {
        canvas.drawRect(
          Rect.fromCenter(center: c, width: 2.4, height: 2.4),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MoneyGuides oldDelegate) => active != oldDelegate.active;
}

class _LineMark extends CustomPainter {
  const _LineMark(this.yang);

  final bool? yang;

  @override
  void paint(Canvas canvas, Size size) {
    final width = math.min(49.0, size.width);
    final paint = Paint()
      ..color = yang == null ? const Color(0x6b99886c) : _gold;
    if (yang == null) {
      for (var x = 0.0; x < width; x += 6) {
        canvas.drawRect(Rect.fromLTWH(x, 0, math.min(2, width - x), 1), paint);
      }
    } else if (yang!) {
      canvas.drawRect(Rect.fromLTWH(0, 0, width, size.height), paint);
    } else {
      canvas.drawRect(Rect.fromLTWH(0, 0, width * .43, size.height), paint);
      canvas.drawRect(
        Rect.fromLTWH(width * .57, 0, width * .43, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LineMark oldDelegate) =>
      yang != oldDelegate.yang;
}

class _DeskHexagrams extends StatelessWidget {
  const _DeskHexagrams({required this.lines, required this.inset});

  final List<CastResult> lines;
  final double inset;

  @override
  Widget build(BuildContext context) {
    final values = [for (final line in lines) line.value];
    final original = hexagramName(values);
    final changed = hexagramName(values, changed: true);
    const label = TextStyle(
      fontFamily: _serif,
      fontSize: 11,
      color: Color(0xffd2b185),
    );
    const name = TextStyle(
      fontFamily: _serif,
      fontSize: 20,
      color: Color(0xffefdab2),
      fontWeight: FontWeight.w600,
      letterSpacing: .8,
    );
    return Container(
      height: 48,
      margin: EdgeInsets.fromLTRB(inset, 12, inset, 0),
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: const BoxDecoration(
        border: Border.symmetric(
          horizontal: BorderSide(color: Color(0x80957342)),
        ),
        gradient: LinearGradient(
          colors: [Color(0x6228473b), Color(0x7021332c)],
        ),
      ),
      child: Semantics(
        label: original == changed
            ? '本卦 $original，静卦'
            : '本卦 $original，之卦 $changed',
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('本卦', style: label),
              const SizedBox(width: 9),
              Text(original, style: name),
              const SizedBox(width: 9),
              if (original == changed)
                const Text('静卦', style: label)
              else ...[
                const Text('之', style: label),
                const SizedBox(width: 9),
                Text(changed, style: name),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DeskKey extends StatelessWidget {
  const _DeskKey({
    super.key,
    required this.title,
    required this.caption,
    required this.height,
    required this.icon,
    this.label,
    this.brass = false,
    this.enabled = true,
    this.pressed = false,
    this.progress,
    this.onTap,
    this.onHold,
  });
  final String title;
  final String caption;
  final IconData icon;
  final double height;
  final String? label;
  final bool brass;
  final bool enabled;
  final bool pressed;
  final double? progress;
  final VoidCallback? onTap;
  final VoidCallback? onHold;

  @override
  Widget build(BuildContext context) {
    final textColor = brass ? const Color(0xff302013) : const Color(0xfff3d9ac);
    final bg = brass
        ? const [Color(0xffedd19c), Color(0xffdfbb83), Color(0xffd4ab70)]
        : const [Color(0xff33433a), Color(0xff27352e), Color(0xff243129)];
    return Semantics(
      label: label ?? title,
      hint: caption,
      container: true,
      excludeSemantics: true,
      button: true,
      enabled: enabled,
      onTap: enabled ? (onTap ?? onHold) : null,
      onLongPress: enabled ? onHold : null,
      child: Transform.translate(
        offset: Offset(0, pressed ? 1 : 0),
        child: Opacity(
          opacity: enabled ? 1 : .58,
          child: Container(
            height: height,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: bg,
              ),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: brass
                    ? const Color(0xfff2d495)
                    : const Color(0xffa88f60),
              ),
              boxShadow: [
                if (!pressed)
                  const BoxShadow(
                    color: Color(0x660a0b08),
                    offset: Offset(0, 2),
                    blurRadius: 4,
                  ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: enabled ? onTap : null,
                child: Ink(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(
                      color: brass
                          ? const Color(0x777c552e)
                          : const Color(0x52ccb685),
                      width: .7,
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (progress case final double value)
                        Positioned(
                          left: 2,
                          right: 2,
                          bottom: 1,
                          child: LinearProgressIndicator(
                            value: value,
                            minHeight: 3,
                            color: const Color(0xff843b2c),
                            backgroundColor: const Color(0x2d39200b),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(icon, size: 18, color: textColor),
                                  const SizedBox(width: 5),
                                  Text(
                                    title,
                                    style: TextStyle(
                                      fontFamily: _serif,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                      letterSpacing: 1.1,
                                      height: 1.22,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                caption,
                                style: TextStyle(
                                  color: brass
                                      ? const Color(0xff4d3721)
                                      : const Color(0xffdbcbad),
                                  fontSize: 11.5,
                                  height: 1.2,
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
            ),
          ),
        ),
      ),
    );
  }
}

class _DeskFooter extends StatelessWidget {
  const _DeskFooter({
    required this.inset,
    required this.lines,
    required this.complete,
    required this.onReset,
    required this.ready,
    required this.holding,
    required this.automatic,
    required this.charge,
    required this.releasedEarly,
    required this.timeInvalid,
    required this.pending,
    required this.height,
  });
  final double inset;
  final List<CastResult> lines;
  final bool complete;
  final VoidCallback? onReset;
  final bool ready;
  final bool holding;
  final bool automatic;
  final bool pending;
  final bool releasedEarly;
  final bool timeInvalid;
  final int charge;
  final double height;

  @override
  Widget build(BuildContext context) {
    final moving = [
      for (var i = 0; i < lines.length; i++)
        if (_isMoving(lines[i])) _lineNames[i],
    ];
    final description = timeInvalid
        ? '起卦时间无效，暂时无法排盘'
        : complete
        ? (moving.isEmpty ? '六爻皆静' : '动爻 · ${moving.join('、')}')
        : !ready
        ? '写好问题，就能开始摇卦'
        : automatic
        ? '正在自动摇，可以随时暂停'
        : pending
        ? '等铜钱停稳，再摇下一次'
        : holding
        ? (charge == CastingController.maxCharge ? '现在松手，让铜钱落下' : '继续按住，满格后松手')
        : releasedEarly
        ? '还没摇好，按住等提示再松手'
        : charge == CastingController.maxCharge
        ? '停摇即可落钱'
        : charge > 0
        ? '继续摇动手机 · $charge / ${CastingController.maxCharge}'
        : lines.isNotEmpty
        ? '再按住龟壳，接着摇'
        : '长按龟壳，或摇动手机';
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: Semantics(
                container: true,
                label: description,
                liveRegion:
                    releasedEarly ||
                    holding && charge == CastingController.maxCharge,
                excludeSemantics: true,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: releasedEarly ? _gold : _dim,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              flex: 2,
              child: Align(
                alignment: Alignment.centerRight,
                child: Semantics(
                  key: const ValueKey('restart-cast'),
                  container: true,
                  label: '另起一卦',
                  excludeSemantics: true,
                  button: true,
                  enabled: onReset != null,
                  onTap: onReset,
                  child: InkWell(
                    excludeFromSemantics: true,
                    onTap: onReset,
                    child: SizedBox(
                      height: height,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.restart_alt,
                              color: onReset != null ? _gold : _dim,
                              size: 17,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '另起一卦',
                              style: TextStyle(
                                fontFamily: _serif,
                                color: onReset != null ? _paper : _dim,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeskDiamond extends StatelessWidget {
  const _DeskDiamond({
    required this.size,
    required this.color,
    this.outline = false,
  });

  final double size;
  final Color color;
  final bool outline;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: math.pi / 4,
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: outline ? Colors.transparent : color,
            border: outline ? Border.all(color: color, width: 1.1) : null,
          ),
        ),
      ),
    );
  }
}

String? _calendarProblem(String stamp) {
  if (stamp.trim().isEmpty) return '这份记录缺少起卦时间。';
  try {
    calendarAt(stamp);
    return null;
  } on FormatException catch (error) {
    return error.message;
  } catch (_) {
    return '无法按这个时间排盘，请核对日期和时区。';
  }
}

class _RepairTimeDialog extends StatefulWidget {
  const _RepairTimeDialog({required this.original, required this.problem});
  final String original;
  final String problem;

  @override
  State<_RepairTimeDialog> createState() => _RepairTimeDialogState();
}

class _RepairTimeDialogState extends State<_RepairTimeDialog> {
  late String _draft = widget.original.replaceFirst('T', ' ');
  late String? _error = widget.problem;

  void _confirm() {
    final stamp = _draft.trim().replaceFirst(' ', 'T');
    final error = _calendarProblem(stamp);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(stamp);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    backgroundColor: const Color(0xfff6f0e1),
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    title: const Text(
      '请核对起卦时间',
      style: TextStyle(
        color: _deskBackground,
        fontFamily: _serif,
        fontSize: 21,
      ),
    ),
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '原来的投掷记录已保留。请填写第一次摇卦的当地时间和时区。确认后会按新时间排盘，旧解读不再沿用。',
          style: TextStyle(color: _deskBackground, fontSize: 15, height: 1.5),
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const ValueKey('cast-time-input'),
          initialValue: _draft,
          minLines: 1,
          maxLines: 2,
          textInputAction: TextInputAction.done,
          autocorrect: false,
          enableSuggestions: false,
          cursorColor: _deskBackground,
          style: const TextStyle(color: _deskBackground),
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xfffffcf5),
            errorText: _error,
            errorMaxLines: 4,
            errorStyle: const TextStyle(color: Color(0xff963f2a)),
            border: const OutlineInputBorder(),
          ),
          onChanged: (text) {
            _draft = text;
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: 7),
        const Text(
          '例如 2026-12-08 10:00:00+08:00',
          style: TextStyle(fontSize: 13, color: Color(0xff625643)),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        style: TextButton.styleFrom(foregroundColor: _deskBackground),
        child: const Text('暂不修改'),
      ),
      FilledButton(
        key: const ValueKey('confirm-cast-time'),
        onPressed: _confirm,
        style: FilledButton.styleFrom(
          backgroundColor: _deskBackground,
          foregroundColor: _paper,
        ),
        child: const Text('确认修正'),
      ),
    ],
  );
}

class _DeskDialog extends StatefulWidget {
  const _DeskDialog({
    required this.ask,
    this.originalQuestion,
    this.toolbar,
    this.previous = false,
    this.onAuto,
    this.initialText = '',
    this.editing = false,
    this.allowManual = false,
    this.onChanged,
  });

  final Widget? toolbar;
  final bool previous;
  final VoidCallback? onAuto;
  final bool ask;
  final String? originalQuestion;
  final String initialText;
  final bool editing;
  final bool allowManual;
  final ValueChanged<String>? onChanged;

  @override
  State<_DeskDialog> createState() => _DeskDialogState();
}

class _DeskDialogState extends State<_DeskDialog> {
  late final _text = TextEditingController(text: widget.initialText);
  final _focus = FocusNode();
  static const _examples = {
    '收钱': '我这周能收到这笔钱吗？',
    '找工作': '我这个月能找到工作吗？',
    '拿证件': '我这周能拿到证件吗？',
  };
  static const _ink = Color(0xff292a24);
  static const _note = Color(0xff64573f);
  static const _pine = Color(0xff304b40);

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool _submitting = false;
  Future<void> _submit({bool automatic = false}) async {
    if (_submitting) return;
    final value = _text.text.trim();
    if (!hasQuestionText(value)) {
      _focus.requestFocus();
      return;
    }
    _submitting = true;
    _focus.unfocus();
    if (widget.previous) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (_) => const _DeskDialog(ask: false),
      );
      if (!mounted || confirm != true) {
        _submitting = false;
        return;
      }
    }
    if (automatic) widget.onAuto?.call();
    Navigator.of(context).pop(value);
  }

  void _openManual({bool importing = false}) {
    _focus.unfocus();
    final question = _text.text.trim();
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            ManualCastPage(initialQuestion: question, initialImport: importing),
      ),
    );
  }

  void _example(String value) {
    setState(
      () => _text.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(
          offset: math.max(0, value.length - 1),
        ),
      ),
    );
    widget.onChanged?.call(value);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final ask = widget.ask;
    final original = widget.originalQuestion;
    final draft = _text.text.trim();
    final ready = hasQuestionText(draft);
    final hint = questionHint(draft);
    final viewport = MediaQuery.sizeOf(context);
    final insets = MediaQuery.viewInsetsOf(context);
    final keyboard = insets.bottom > 0;
    final narrow =
        viewport.width < 360 || MediaQuery.textScalerOf(context).scale(14) > 18;
    final space =
        viewport.height -
        insets.bottom -
        MediaQuery.paddingOf(context).vertical;
    final tight = keyboard && (space < 476 || narrow);
    final margin = narrow ? 16.0 : 21.0;
    final presets = draft.isEmpty || _examples.containsValue(draft);
    final supplement = ask && !widget.editing && !widget.allowManual;
    final title = original != null
        ? '原问'
        : supplement
        ? '补写当时的问题'
        : ask
        ? (widget.editing ? '修改问题' : '你想问什么？')
        : '另起一卦？';
    final action = original != null
        ? '返回卦桌'
        : supplement
        ? '保存并继续'
        : ask
        ? (widget.editing ? '保存修改' : '自动摇 6 次')
        : '重新起卦';
    final accent = ask || original != null ? _pine : const Color(0xff893f2c);
    final form = Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: narrow ? 12 : 16,
        vertical: tight ? 5 : 10,
      ),
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 410),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xfff5efdf),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xffbc9d69)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x990a0705),
                blurRadius: 26,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: CustomPaint(
            painter: const _DeskPaperGrain(),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                margin,
                keyboard ? 12 : 20,
                margin,
                widget.allowManual ? 5 : 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: TextStyle(
                              fontFamily: _serif,
                              color: _ink,
                              fontSize: tight ? 20 : 24,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.8,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ),
                      if (widget.previous)
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: _pine,
                            minimumSize: const Size(44, 46),
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text(
                            '看上次的卦',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      else if (widget.allowManual)
                        IconButton(
                          tooltip: '先看卦桌',
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 21,
                            color: _note,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          constraints: const BoxConstraints(
                            minWidth: 42,
                            minHeight: 42,
                          ),
                          padding: EdgeInsets.zero,
                        )
                      else if (!tight && !narrow && ask)
                        const CustomPaint(
                          size: Size(76, 36),
                          painter: _CoinRubbing(),
                        ),
                    ],
                  ),
                  if (!tight) const SizedBox(height: 8),
                  if (original != null)
                    SelectableText(
                      original,
                      style: const TextStyle(
                        fontFamily: _serif,
                        color: _ink,
                        fontSize: 17,
                        height: 1.7,
                      ),
                    )
                  else if (!ask || (!tight && draft.isEmpty))
                    Text(
                      ask ? '写一件事，或点下面的例子。' : '重新开始会清除这次的问题、摇卦记录和解卦结果。',
                      style: const TextStyle(
                        color: _note,
                        fontSize: 14,
                        height: 1.6,
                      ),
                    ),
                  if (ask) ...[
                    SizedBox(height: tight ? 8 : 14),
                    TextField(
                      key: const ValueKey('casting-question'),
                      controller: _text,
                      focusNode: _focus,
                      autofocus: true,
                      scrollPadding: const EdgeInsets.all(10),
                      minLines: tight
                          ? 1
                          : keyboard
                          ? 2
                          : 3,
                      maxLines: tight ? 2 : 4,
                      maxLength: 240,
                      cursorColor: _pine,
                      textInputAction: TextInputAction.done,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 16,
                        height: 1.5,
                      ),
                      decoration: InputDecoration(
                        counterText: draft.length < 180 ? '' : null,
                        counterStyle: const TextStyle(color: _note),
                        contentPadding: EdgeInsets.all(tight ? 9 : 13),
                        hintText: '比如，我这周能找到工作吗？',
                        suffixIcon: _text.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: '清空问题',
                                icon: const Icon(
                                  Icons.cancel_outlined,
                                  size: 20,
                                  color: _note,
                                ),
                                onPressed: () => _example(''),
                              ),
                        hintMaxLines: 2,
                        hintStyle: const TextStyle(color: Color(0xff736b5b)),
                        filled: true,
                        fillColor: const Color(0xfffffcf5),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: const BorderSide(
                            color: Color(0xffb6a78c),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: const BorderSide(
                            color: _pine,
                            width: 1.6,
                          ),
                        ),
                      ),
                      onChanged: (value) {
                        widget.onChanged?.call(value);
                        setState(() {});
                      },
                      onEditingComplete: _submit,
                    ),
                    if (presets && !(tight && draft.isNotEmpty))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          children: [
                            if (!narrow) ...[
                              const Text(
                                '点这里填',
                                style: TextStyle(color: _note, fontSize: 12),
                              ),
                              const SizedBox(width: 10),
                            ],
                            for (final entry in _examples.entries)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  child: OutlinedButton(
                                    key: ValueKey('question-${entry.key}'),
                                    onPressed: () => _example(entry.value),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: draft == entry.value
                                          ? const Color(0xfff8f2e3)
                                          : _pine,
                                      backgroundColor: draft == entry.value
                                          ? _pine
                                          : const Color(0x0a304b40),
                                      side: BorderSide(
                                        color: draft == entry.value
                                            ? _pine
                                            : const Color(0xffa9ad98),
                                        width: .8,
                                      ),
                                      minimumSize: const Size(0, 32),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 4,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(entry.key, maxLines: 1),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      )
                    else if (hint != null || (supplement && !tight))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          hint ?? '补写问题会保留已有的投掷记录。',
                          style: const TextStyle(
                            color: _note,
                            fontSize: 12,
                            height: 1.65,
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (original == null) ...[
                        Expanded(
                          flex: widget.allowManual ? 3 : 1,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                              ),
                              disabledForegroundColor: const Color(0xff6a655b),
                              backgroundColor: widget.allowManual
                                  ? const Color(0x14304b40)
                                  : null,
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                              foregroundColor: widget.allowManual
                                  ? _pine
                                  : _note,
                              minimumSize: const Size(44, 48),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                            ),
                            onPressed: widget.allowManual
                                ? (ready ? _submit : null)
                                : () => Navigator.of(context).pop(),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                widget.allowManual
                                    ? '自己摇'
                                    : !ask
                                    ? '保留此卦'
                                    : widget.editing
                                    ? '取消'
                                    : '暂不填写',
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        flex: widget.allowManual ? 4 : 2,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            foregroundColor: const Color(0xfffff6e3),
                            backgroundColor: accent,
                            disabledBackgroundColor: const Color(0xffddd6c6),
                            disabledForegroundColor: const Color(0xff6a655b),
                            minimumSize: const Size(44, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                            textStyle: const TextStyle(
                              fontFamily: _serif,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1,
                            ),
                          ),
                          onPressed: original != null
                              ? () => Navigator.of(context).pop()
                              : !ask
                              ? () => Navigator.of(context).pop(true)
                              : !ready
                              ? null
                              : () => _submit(automatic: widget.allowManual),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(action, maxLines: 1),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (widget.allowManual) ...[
                    if (!tight) const SizedBox(height: 9),
                    const Divider(height: 1, color: Color(0x449c8057)),
                    Row(
                      children: [
                        for (final importing in [false, true]) ...[
                          if (importing)
                            Container(
                              width: 1,
                              height: 16,
                              color: const Color(0x449c8057),
                            ),
                          Expanded(
                            child: TextButton(
                              key: ValueKey(
                                importing ? 'import-cast' : 'manual-cast',
                              ),
                              onPressed: () =>
                                  _openManual(importing: importing),
                              style: TextButton.styleFrom(
                                foregroundColor: _pine,
                                minimumSize: const Size(0, 48),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  children: [
                                    Icon(
                                      importing
                                          ? Icons.content_paste_outlined
                                          : Icons.edit_note_rounded,
                                      size: importing ? 17 : 21,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      importing ? '导入卦案' : '手工录卦',
                                      maxLines: 1,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final toolbar = widget.toolbar;
    if (toolbar == null || space < 160) return form;
    return Column(
      children: [
        Material(
          color: const Color(0xff192320),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: toolbar,
            ),
          ),
        ),
        Expanded(child: form),
      ],
    );
  }
}

class _CoinRubbing extends CustomPainter {
  const _CoinRubbing();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .95
      ..color = const Color(0x99655331);
    final paper = Paint()..color = const Color(0xfff5efdf);
    for (final (n, offset) in [
      const Offset(16, 18),
      const Offset(60, 18),
      const Offset(38, 14),
    ].indexed) {
      canvas.save();
      canvas.translate(offset.dx, offset.dy);
      canvas.rotate([-.34, .43, .09][n]);
      canvas.drawCircle(Offset.zero, 15, paper);
      canvas.drawCircle(Offset.zero, 15, stroke);
      canvas.drawCircle(Offset.zero, 12.6, stroke);
      canvas.drawRect(const Rect.fromLTWH(-4, -4, 8, 8), stroke);
      for (int i = 0; i < 4; i++) {
        canvas.drawLine(const Offset(-2.5, -8), const Offset(2.5, -8), stroke);
        canvas.drawLine(const Offset(0, -10.5), const Offset(0, -6), stroke);
        canvas.rotate(math.pi / 2);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CoinRubbing oldDelegate) => false;
}

class _DeskPaperGrain extends CustomPainter {
  const _DeskPaperGrain();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final paint = Paint()
      ..color = const Color(0x117b6032)
      ..strokeWidth = .5;
    for (var y = -size.width * .07; y <= size.height; y += 4) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y + size.width * .07),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DeskPaperGrain oldDelegate) => false;
}
