part of 'reading.dart';

const _folioInk = Color(0xff292a24);
const _folioMuted = Color(0xff625e50);
const _folioRed = Color(0xff8b4234);
const _folioGreen = Color(0xff374c47);
const _folioRule = Color(0xffbbb19b);
const _folioCream = Color(0xffeee8d8);
const _folioDark = Color(0xff202824);
const _folioHeaderInk = Color(0xffefe7d5);
const _folioFieldColor = Color(0xfff7f2e5);

const _folioProse = TextStyle(
  fontFamily: 'serif',
  fontSize: 16,
  height: 1.8,
  color: _folioInk,
);
const _folioSmall = TextStyle(fontSize: 13, height: 1.55, color: _folioMuted);
const _folioSubheading = TextStyle(
  fontFamily: 'serif',
  fontSize: 20,
  height: 1.5,
  fontWeight: FontWeight.w600,
  color: _folioGreen,
);
const _folioBorder = BorderSide(color: _folioRule);

class _FolioFrame extends StatelessWidget {
  const _FolioFrame({
    required this.title,
    required this.backLabel,
    required this.body,
    this.navigation,
    this.showSettings = false,
    this.onSettings,
  });

  final String title;
  final String backLabel;
  final Widget body;
  final Widget? navigation;
  final bool showSettings;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      colorScheme: const ColorScheme.light(
        primary: _folioGreen,
        onPrimary: _folioHeaderInk,
        surface: _folioCream,
        onSurface: _folioInk,
        error: _folioRed,
      ),
      useMaterial3: true,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: theme,
        child: Scaffold(
          backgroundColor: _folioDark,
          body: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: showSettings ? 4 : 0,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () => Navigator.maybePop(context),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              foregroundColor: _folioHeaderInk,
                              minimumSize: const Size(48, 50),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.chevron_left, size: 21),
                                Text(
                                  backLabel,
                                  style: _folioProse.copyWith(
                                    fontSize: 14,
                                    color: _folioHeaderInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontFamily: 'serif',
                            color: _folioHeaderInk,
                            fontSize: 17,
                            letterSpacing: 2.4,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: (showSettings
                              ? Tooltip(
                                  message: '模型设置',
                                  excludeFromSemantics: true,
                                  child: TextButton.icon(
                                    key: const ValueKey('folio-model-settings'),
                                    onPressed: onSettings,
                                    style: TextButton.styleFrom(
                                      minimumSize: const Size(72, 48),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      foregroundColor: _folioHeaderInk,
                                    ),
                                    icon: const Icon(Icons.tune, size: 17),
                                    label: const Text(
                                      '模型',
                                      style: TextStyle(fontSize: 13),
                                    ),
                                  ),
                                )
                              : const SizedBox(height: 50)),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(color: Color(0xffaa997d), height: 1),
                ?navigation,
                Expanded(child: body),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FolioTabs extends StatelessWidget {
  const _FolioTabs({required this.selected, required this.onSelect});

  static const _titles = ['卦盘', '解卦', '经文'];

  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xffe6dfce),
    child: DecoratedBox(
      decoration: const BoxDecoration(border: Border(bottom: _folioBorder)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          children: [
            for (final (index, label) in _titles.indexed)
              Expanded(
                child: Semantics(
                  selected: selected == index,
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: TextButton(
                          key: ValueKey('folio-tab-$index'),
                          onPressed: () => onSelect(index),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 46),
                            shape: const RoundedRectangleBorder(),
                            foregroundColor: selected == index
                                ? _folioRed
                                : _folioMuted,
                            padding: const EdgeInsets.all(4),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 15,
                              letterSpacing: 1.6,
                              fontWeight: selected == index
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                      if (selected == index)
                        const IgnorePointer(
                          child: ColoredBox(
                            color: _folioRed,
                            child: SizedBox(width: 28, height: 2),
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

class _FolioPaper extends StatelessWidget {
  const _FolioPaper({super.key, this.scrollKey, required this.children});

  final Key? scrollKey;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final narrow = constraints.maxWidth <= 355;
      final binding = narrow ? 8.0 : 12.0;
      final margin = ((constraints.maxWidth - 620) / 2).clamp(
        0.0,
        double.infinity,
      );
      return CustomPaint(
        painter: _FolioPaperPainter(binding),
        child: DefaultTextStyle(
          style: _folioProse,
          child: ListView(
            key: scrollKey,
            padding: EdgeInsets.fromLTRB(
              margin + binding + (narrow ? 11 : 15),
              17,
              margin + binding + (narrow ? 11 : 15),
              36 + MediaQuery.paddingOf(context).bottom,
            ),
            children: children,
          ),
        ),
      );
    },
  );
}

class _FolioPaperPainter extends CustomPainter {
  const _FolioPaperPainter(this.binding);

  final double binding;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(bounds, Paint()..color = _folioCream);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xfff8f4e7), Color(0x00faf7eb)],
          radius: 1.10,
          center: Alignment(-.84, -.63),
        ).createShader(bounds),
    );
    final fibre = Paint()
      ..color = const Color(0x0d765d38)
      ..strokeWidth = .6;
    for (var y = -28.0; y < size.height; y += 8) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y + size.width * .067),
        fibre,
      );
    }
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0x2eaf9a80),
            Colors.transparent,
            Colors.transparent,
            Color(0x2baa9b82),
          ],
          stops: [0, .035, .98, 1],
        ).createShader(bounds),
    );
    final margin = Paint()
      ..color = const Color(0x61ada18a)
      ..strokeWidth = 1;
    for (final x in [binding, size.width - binding]) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), margin);
    }
  }

  @override
  bool shouldRepaint(_FolioPaperPainter oldDelegate) =>
      binding != oldDelegate.binding;
}

class _FolioHeading extends StatelessWidget {
  const _FolioHeading(this.imprint, this.title);

  final String imprint;
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 17),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          imprint,
          style: _folioSmall.copyWith(color: _folioGreen, letterSpacing: .7),
        ),
        const SizedBox(height: 5),
        Semantics(
          header: true,
          child: Text(
            title,
            style: _folioProse.copyWith(
              color: const Color(0xff262d27),
              fontSize: title.length > 36
                  ? 17
                  : (MediaQuery.sizeOf(context).width <= 355 ? 20 : 22),
              height: 1.55,
              letterSpacing: .6,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _FolioSectionTitle extends StatelessWidget {
  const _FolioSectionTitle(this.title, {this.detail, this.spaceAbove = 22});

  final String title;
  final String? detail;
  final double spaceAbove;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: spaceAbove, bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          flex: 3,
          child: Semantics(
            header: true,
            child: Text(title, style: _folioSubheading),
          ),
        ),
        if (detail case final String text) ...[
          const SizedBox(width: 10),
          Flexible(
            flex: 2,
            child: Text(text, style: _folioSmall, textAlign: TextAlign.end),
          ),
        ],
      ],
    ),
  );
}

class _FolioRules extends StatelessWidget {
  const _FolioRules({
    required this.child,
    this.bottom = false,
    this.doubleTop = false,
  });

  final Widget child;
  final bool bottom;
  final bool doubleTop;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(
        top: _folioBorder,
        bottom: bottom ? _folioBorder : BorderSide.none,
      ),
    ),
    child: doubleTop
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Divider(color: _folioRule, height: 1),
              ),
              child,
            ],
          )
        : child,
  );
}

class _FolioDisclosure extends StatelessWidget {
  const _FolioDisclosure({
    required super.key,
    required this.heading,
    required this.children,
    this.initiallyExpanded = false,
  });

  final String heading;
  final List<Widget> children;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) => _FolioRules(
    child: ExpansionTile(
      key: PageStorageKey(key!),
      title: Text(
        heading,
        style: _folioProse.copyWith(fontWeight: FontWeight.w600, height: 1.55),
      ),
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 14),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      expandedAlignment: Alignment.centerLeft,
      minTileHeight: 47,
      collapsedIconColor: _folioMuted,
      iconColor: _folioMuted,
      shape: const Border(),
      collapsedShape: const Border(),
      initiallyExpanded: initiallyExpanded,
      children: children,
    ),
  );
}

class _Observation extends StatelessWidget {
  const _Observation({
    required this.text,
    this.explanation,
    this.label = '应期  ·  供观察',
  });
  final String label;
  final String text;
  final String? explanation;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 14, bottom: 4),
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
    decoration: const BoxDecoration(
      color: Color(0x0e284637),
      border: Border(left: BorderSide(color: _folioGreen, width: 2)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _folioGreen,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 3),
        Text(text, style: _folioProse.copyWith(fontWeight: FontWeight.w600)),
        if (explanation != null) Text(explanation!, style: _folioSmall),
      ],
    ),
  );
}

class _FolioPassage extends StatelessWidget {
  const _FolioPassage({
    required this.rubric,
    required this.paragraphs,
    this.isVerdict = false,
  });

  final String rubric;
  final List<String> paragraphs;
  final bool isVerdict;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: isVerdict
          ? const EdgeInsets.symmetric(vertical: 15)
          : const EdgeInsets.fromLTRB(0, 8, 0, 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xff9b5141)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Semantics(
                label: rubric,
                excludeSemantics: true,
                child: Text(
                  rubric.split('').join('\n'),
                  textAlign: TextAlign.center,
                  style: _folioProse.copyWith(
                    fontSize: 14,
                    height: 1.3,
                    color: _folioRed,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, paragraph) in paragraphs.indexed)
                  Padding(
                    padding: EdgeInsets.only(top: index == 0 ? 0 : 9),
                    child: Text(
                      paragraph,
                      style: _folioProse.copyWith(
                        fontSize: isVerdict
                            ? (MediaQuery.sizeOf(context).width <= 355
                                  ? 20
                                  : 22)
                            : 18,
                        height: isVerdict ? 1.67 : 1.85,
                        fontWeight: isVerdict
                            ? FontWeight.w600
                            : FontWeight.w500,
                        letterSpacing: isVerdict ? 1.1 : 0,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    return isVerdict ? _FolioRules(bottom: true, child: content) : content;
  }
}

ButtonStyle _folioButtonStyle({required bool filled}) => ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size(48, 46)),
  shape: const WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(6))),
  ),
  padding: const WidgetStatePropertyAll(
    EdgeInsets.symmetric(horizontal: 17, vertical: 8),
  ),
  textStyle: const WidgetStatePropertyAll(
    TextStyle(
      fontFamily: 'serif',
      fontSize: 15,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.1,
      height: 1.55,
    ),
  ),
  side: filled
      ? null
      : const WidgetStatePropertyAll(BorderSide(color: Color(0xff8c856e))),
);

class _FolioSpinner extends StatelessWidget {
  const _FolioSpinner();

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 22,
    child: MediaQuery.disableAnimationsOf(context)
        ? const CircularProgressIndicator(
            value: .72,
            strokeWidth: 1.5,
            color: _folioRed,
            backgroundColor: _folioRule,
          )
        : const CircularProgressIndicator(
            strokeWidth: 1.5,
            color: _folioRed,
            backgroundColor: _folioRule,
          ),
  );
}

class _FolioStatus extends StatelessWidget {
  const _FolioStatus(
    this.heading, {
    this.message,
    this.actionLabel,
    this.onAction,
    this.busy = false,
  });

  final String heading;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool busy;

  @override
  Widget build(BuildContext context) => _FolioRules(
    bottom: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 17),
      child: Column(
        children: [
          Semantics(
            liveRegion: true,
            child: Column(
              children: [
                if (busy) ...[
                  const _FolioSpinner(),
                  const SizedBox(height: 12),
                ],
                Text(
                  heading,
                  style: _folioSubheading,
                  textAlign: TextAlign.center,
                ),
                if (message case final String text)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      text,
                      textAlign: TextAlign.center,
                      style: _folioProse.copyWith(
                        fontSize: 14,
                        color: _folioMuted,
                        height: 1.55,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (actionLabel case final String text) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: FilledButton(
                onPressed: onAction,
                style: _folioButtonStyle(filled: true),
                child: Text(text),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _TimingDifference extends StatelessWidget {
  const _TimingDifference({
    required this.remote,
    required this.local,
    required this.onInspect,
  });
  final _TimingChoice remote;
  final _Window local;
  final ValueChanged<int> onInspect;

  @override
  Widget build(BuildContext context) => _FolioDisclosure(
    key: const ValueKey('timing-difference'),
    heading: '候日有分歧\n模型取${remote.day}，本机取${local.choice.day}',
    initiallyExpanded: true,
    children: [
      Text('本机依据  ${local.why}', style: _folioProse),
      const Text('两处都只供观察，不能据此确定事情何时办成。', style: _folioSmall),
      Wrap(
        spacing: 12,
        children: [
          for (final (name, choice) in [('模型', remote), ('本机', local.choice)])
            TextButton(
              key: ValueKey('timing-link-${choice.day}'),
              onPressed: () => onInspect(choice.position),
              child: Text('$name · 核对${lineNames[choice.position - 1]}'),
            ),
        ],
      ),
    ],
  );
}

class _BriefSummary extends StatelessWidget {
  const _BriefSummary(this.answer, this.brief, this.onInspect);
  final ReadingAnswer answer;
  final ReadingBrief brief;
  final ValueChanged<int> onInspect;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('为什么这样看', style: _folioSubheading),
          const SizedBox(height: 6),
          Text(brief.reason, style: _folioProse),
          const SizedBox(height: 3),
          Wrap(
            spacing: 12,
            children: [
              for (final index in [brief.main, ?brief.other])
                TextButton(
                  key: ValueKey('brief-link-$index'),
                  style: TextButton.styleFrom(
                    foregroundColor: _folioGreen,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: const Size(44, 44),
                    shape: const RoundedRectangleBorder(),
                  ),
                  onPressed: () => onInspect(answer._positions[index - 1]),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          '${index == brief.main ? '主要依据' : '对照'} · ${answer._links[index - 1]}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      const Icon(Icons.chevron_right, size: 17),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReadingWindow extends StatelessWidget {
  const _ReadingWindow(this.chart, this.option, {this.sign, this.explanation});
  final Map<String, Object?> chart;
  final _TimingChoice? option;
  final String? sign;
  final String? explanation;

  @override
  Widget build(BuildContext context) {
    final choice = option;
    if (choice == null) {
      if (sign == null) return const SizedBox.shrink();
      return _Observation(
        label: '可以留意',
        text: sign!,
        explanation: '盘面不足以判断具体日期。',
      );
    }
    return _Observation(
      label: '值得留意的时间',
      text: _watchLabel(chart, choice),
      explanation: sign ?? explanation ?? '这一天可以留意进展，结果仍需核实。',
    );
  }
}

class _EvidenceOverview extends StatelessWidget {
  const _EvidenceOverview(this.answer, this.onInspect);
  final ReadingAnswer answer;
  final ValueChanged<int> onInspect;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: _FolioRules(
      bottom: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (effect, label) in const [
            ('有利', '有利'),
            ('受阻', '阻力'),
            ('待变', '待变'),
            ('中性', '参照'),
          ])
            if (answer._effects.contains(effect))
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 10, right: 10),
                    child: Text(
                      label,
                      style: _folioProse.copyWith(
                        fontWeight: FontWeight.bold,
                        color: effect == '受阻' ? _folioRed : _folioGreen,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Wrap(
                      children: [
                        for (final (i, item) in answer._effects.indexed)
                          if (item == effect)
                            TextButton(
                              key: ValueKey('effect-link-$i'),
                              onPressed: () => onInspect(answer._positions[i]),
                              child: Text('${answer._links[i]} ›'),
                            ),
                      ],
                    ),
                  ),
                ],
              ),
        ],
      ),
    ),
  );
}
