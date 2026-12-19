part of 'tabletop.dart';

const _plate = AssetImage('assets/tabletop/desk_yangping.png');
const _obverse = AssetImage('assets/tabletop/qianlong_obverse.png');
const _reverse = AssetImage('assets/tabletop/qianlong_reverse.png');

// These obverses are display props before the first draw only.
final _firstDesk = CoinToss([false, false, false], math.Random(81));

class _RitualScene extends StatelessWidget {
  const _RitualScene({
    required this.style,
    required this.pose,
    required this.grip,
    required this.previous,
    required this.toss,
    required this.elapsed,
    required this.reducedMotion,
  });

  final _DeskStyle style;
  final RitualPose pose;
  final double grip;
  final CoinToss? previous;
  final CoinToss? toss;
  final Duration? elapsed;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    final ms = elapsed?.inMilliseconds;
    final flight = toss;
    final insert =
        !reducedMotion &&
        ms != null &&
        flight != null &&
        ms >= -195 &&
        ms < flight.duration.inMilliseconds + 40;
    final shot = insert
        ? _Shot.pour(ms)
        : _Shot.grip(pose, reducedMotion ? 0 : grip, ms);
    final coins = flight ?? previous ?? _firstDesk;
    final follow = insert ? _smooth((ms + 64) / 675) : 0.0;
    final zoom = insert ? 1.56 : 1.0;
    final framing = insert
        ? Offset(1118 + 130 * follow, 693 + 79 * follow)
        : tableSize.center(Offset.zero);
    final camera = Matrix4.translationValues(
      tableSize.width / 2 - framing.dx * zoom,
      tableSize.height / 2 - framing.dy * zoom,
      0,
    )..scaleByDouble(zoom, zoom, 1, 1);
    final display = flight == null ? grip < .98 : ms == null || ms >= 0;
    Widget cash() => Stack(
      fit: StackFit.expand,
      children: [
        for (final coin in coins.coins)
          if (ms == null || elapsed! >= coin.offset)
            _CashCoin.flight(
              coin: coin,
              t: ms == null ? 1 : coin.progress(elapsed!),
            ),
      ],
    );
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        alignment: const Alignment(.5, -1),
        child: SizedBox.fromSize(
          size: tableSize,
          child: Transform.scale(
            scale: 1.045,
            alignment: const Alignment(.5, -1),
            child: Transform(
              transform: camera,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (style.custom)
                    _PhotoPlate(style)
                  else
                    const Image(
                      image: _plate,
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.medium,
                    ),
                  if (!reducedMotion && !style.custom)
                    const Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: 560,
                      child: _Incense(),
                    ),
                  if (!insert && display) cash(),
                  _Hands(shot, key: const ValueKey('actor')),
                  if (insert && display)
                    ClipPath(clipper: _Aperture(shot), child: cash()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Only the air needs continuous updates. Pause on dialogs, readings, app
// backgrounding, and when the platform requests reduced motion.
class _Incense extends StatefulWidget {
  const _Incense();

  @override
  State<_Incense> createState() => _IncenseState();
}

class _IncenseState extends State<_Incense> with WidgetsBindingObserver {
  final _time = ValueNotifier<double>(0);
  Timer? _timer;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible =
        TickerMode.valuesOf(context).enabled &&
        ModalRoute.isCurrentOf(context) == true;
    _sync(WidgetsBinding.instance.lifecycleState);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _sync(state);

  void _sync(AppLifecycleState? state) {
    if (_visible && (state == null || state == AppLifecycleState.resumed)) {
      _timer ??= Timer.periodic(
        const Duration(milliseconds: 50),
        (_) => _time.value += .05,
      );
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _AirPainter(_time)));
}

class _AirPainter extends CustomPainter {
  _AirPainter(this.time) : super(repaint: time);
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final seconds = time.value;
    final paint = Paint()..style = PaintingStyle.stroke;
    // The two edges of the plume drift with the moving air above the ember.
    for (var strand = 0; strand < 4; strand++) {
      final path = Path()..moveTo(1924, 138);
      for (var i = 1; i <= 36; i++) {
        final u = i / 36;
        final wave = math.sin(seconds * 1.24 - u * 6.3 + strand * .52);
        final drift = math.sin(seconds * .73 - u * 2.6);
        path.lineTo(
          1924 + u * (53 + 34 * wave + 31 * drift + strand * 8),
          138 - u * 150,
        );
      }
      paint
        ..color = const Color(0x31c2d0e2)
        ..strokeWidth = strand == 0 ? 12 : 5
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, strand == 0 ? 12 : 3);
      canvas.drawPath(path, paint);
    }
    paint
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6);
    for (var i = 0; i < 54; i++) {
      final f = (i * .618 + seconds * (.024 + i % 5 * .004)) % 1;
      final x =
          150 + i * 311 % 964 + 116 * f + 24 * math.sin(seconds * .43 + i * 7);
      final y = 48 + f * 507 - x * .15;
      final fade = math.sin(math.pi * f) * (.25 + .16 * math.sin(seconds + i));
      paint.color = Color.fromRGBO(255, 236, 194, fade);
      canvas.drawCircle(Offset(x, y), 1.7 + i % 4 * .57, paint);
    }
  }

  @override
  bool shouldRepaint(_AirPainter oldDelegate) => oldDelegate.time != time;
}
