part of 'tabletop.dart';

class _CashCoin extends StatelessWidget {
  const _CashCoin.flight({required this.coin, required this.t});

  final TossedCoin coin;
  final double t;

  @override
  Widget build(BuildContext context) {
    final metal = _CoinMetal(coin, t);
    const side = 116.0; // The photographs have a narrow transparent margin.
    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(painter: metal),
        if (metal.faceVisible)
          Positioned(
            left: metal.center.dx - side / 2,
            top: metal.center.dy - side / 2,
            width: side,
            height: side,
            child: Transform(
              alignment: Alignment.center,
              // Prefilter the relief before a grazing projection compresses
              // the lettering into a few pixels.
              filterQuality: FilterQuality.medium,
              transform: metal.face,
              child: ColorFiltered(
                colorFilter: metal.exposure,
                child: Image(
                  key: ValueKey('cash-${coin.index}'),
                  image: metal.back ? _reverse : _obverse,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// Local +Z is the visible face. The photograph, struck rim and square bore
// share one pinhole projection, including the offset to the upper surface.
class _CoinMetal extends CustomPainter {
  _CoinMetal(this.coin, this.t) : ground = coin.tablePosition(t) {
    final spin = coin.rotation(t);
    final remaining = (1 - t) * (1 - t);
    final axis = (coin.index - 1) * .52 + coin.yaw * .45;
    final twist = coin.spinDirection * remaining;
    final frame = Matrix4.rotationX(_pitch)
      ..rotateZ(axis + .51 * twist)
      ..rotateX(spin)
      ..rotateZ((coin.showsBack ? 1 : -1) * (coin.yaw - axis) + 2.05 * twist);
    back = frame.entry(2, 2) >= 0;
    // Turn the coin over on its local axis to keep the inscription legible.
    if (!back) frame.rotateX(math.pi);
    final inverse = frame.getRotation()..transpose();
    light = inverse.transformed(_window);
    halfway = inverse.transformed(_halfway);
    normal = frame.transformed3(Vector3(0, 0, 1));
    final support = _support(spin);
    height = math.max(support, _flightHeight());
    clearance = height - support;
    center = ground - Offset(0, height * _rise);
    final distance = _focal - height * _up.z;
    final scale = _focal / distance;
    projection = Matrix4.identity()
      ..setEntry(3, 2, -1 / distance)
      ..scaleByDouble(scale, scale, 1, 1)
      ..multiply(frame);
    faceVisible = normal.z * distance > _half;
    face = projection.clone()..translateByDouble(0, 0, _half, 1);
    right = frame.transformed3(Vector3(1, 0, 0));
    down = frame.transformed3(Vector3(0, 1, 0));
  }

  final TossedCoin coin;
  final double t;
  final Offset ground;
  late final Offset center;
  late final double height, clearance;
  late final bool back, faceVisible;
  late final Matrix4 projection, face;
  late final Vector3 right, down, normal, light, halfway;

  static const _radius = 59.0, _half = 3.6, _bore = 11.8;
  static const _focal = 2820.0;
  static final _pitch = math.acos(.75);
  static final _rise = math.sin(_pitch);
  static final _up = Vector3(0, -_rise, math.cos(_pitch));
  static final _window = Vector3(-.57, -.72, .40)..normalize();
  static final _halfway = (_window + Vector3(0, 0, 1))..normalize();

  static double _support(double angle) =>
      _radius * math.sin(angle).abs() + _half * math.cos(angle).abs();

  // Interpolate the centre heights at actual rim strikes. Adding the
  // instantaneous radius to the arc would make it bob on every revolution.
  double _flightHeight() {
    if (t >= impactPhases.last) return 0; // Rock on the rim, then lie flat.
    var start = 0.0, base = 0.0;
    for (final end in impactPhases) {
      final next = _support(coin.rotation(end));
      if (t <= end) {
        base += (next - base) * (t - start) / (end - start);
        break;
      }
      base = next;
      start = end;
    }
    return base + coin.projectedLift(t) / _rise;
  }

  // Retain the patina and the dark recesses of the original bronze.
  ColorFilter get exposure {
    final glint = math.pow(math.max(0.0, halfway.z), 28);
    final gain = .715 + .895 * math.max(0.0, light.z) + .29 * glint;
    return ColorFilter.matrix([
      gain * 1.045,
      0,
      0,
      0,
      0,
      0,
      gain,
      0,
      0,
      0,
      0,
      0,
      gain * .97,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ]);
  }

  static final _plate = Path()
    ..fillType = PathFillType.evenOdd
    ..addOval(Rect.fromCircle(center: Offset.zero, radius: _radius - 1))
    ..addRect(const Rect.fromLTRB(-_bore, -_bore, _bore, _bore));

  @override
  void paint(Canvas canvas, Size size) {
    _shadow(canvas);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (faceVisible) _walls(canvas);
    _edge(canvas);
    if (faceVisible) {
      canvas.transform(face.storage);
      canvas.drawPath(_plate, Paint()..color = const Color(0xff544128));
    }
    canvas.restore();
  }

  // Project the disk onto the desk along the window rays. Each point
  // travels a different distance when the coin stands on its edge.
  void _shadow(Canvas canvas) {
    Path footprint(Vector3 source, double elevation) {
      final ray = source.scaled(1 / _up.dot(source));
      final u = right - ray.scaled(_up.dot(right));
      final v = down - ray.scaled(_up.dot(down));
      final shift = (_up - ray)..scale(elevation);
      final matrix = Matrix4.identity()
        ..setEntry(0, 0, u.x)
        ..setEntry(1, 0, u.y)
        ..setEntry(0, 1, v.x)
        ..setEntry(1, 1, v.y)
        ..setTranslationRaw(ground.dx + shift.x, ground.dy + shift.y, 0);
      return _plate.transform(matrix.storage);
    }

    final paint = Paint()
      ..color = Color.fromRGBO(16, 7, 2, .68 / (1 + height * .004))
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3.6 + height * .17);
    canvas.drawPath(footprint(_window, height + _half), paint);
    if (clearance >= 36) return;
    final contact = .72 * math.exp(-clearance * .16);
    final cosine = normal.dot(_up);
    final sine = math.sqrt(math.max(0.0, 1 - cosine * cosine));
    paint
      ..color = Color.fromRGBO(11, 5, 2, contact * cosine * cosine)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3.2 + height * .09);
    canvas.drawPath(footprint(_up, height), paint);
    if (sine < .04) return;

    // On edge the footprint collapses to a line. Anchor the occlusion
    // to the single lowest point, tangent to the circle at that point.
    final tangent = normal.cross(_up);
    final lowest = (_up - normal.scaled(cosine))..scale(-_radius / sine);
    lowest.addScaled(normal, -_half * cosine.sign);
    lowest.addScaled(_up, height - clearance);
    paint
      ..color = Color.fromRGBO(11, 5, 2, contact * sine)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2.4 + clearance * .2);
    canvas.save();
    canvas.translate(ground.dx + lowest.x, ground.dy + lowest.y);
    canvas.rotate(math.atan2(tangent.y, tangent.x));
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 44 - 16 * sine, height: 9),
      paint,
    );
    canvas.restore();
  }

  Offset _point(double x, double y, double z) {
    final p = projection.perspectiveTransform(Vector3(x, y, z));
    return Offset(p.x, p.y);
  }

  void _walls(Canvas canvas) {
    const corners = [
      Offset(-_bore, -_bore),
      Offset(_bore, -_bore),
      Offset(_bore, _bore),
      Offset(-_bore, _bore),
    ];
    final paint = Paint();
    for (var i = 0; i < 4; i++) {
      final a = corners[i], b = corners[(i + 1) % 4];
      final inward = (a + b) / (-2 * _bore);
      if (inward.dx * right.z + inward.dy * down.z < 0) continue;
      final diffuse = inward.dx * light.x + inward.dy * light.y;
      paint.color = Color.lerp(
        const Color(0xff211509),
        const Color(0xff8f7040),
        math.max(0.0, diffuse),
      )!;
      final wall = Path()
        ..addPolygon([
          _point(a.dx, a.dy, -_half),
          _point(b.dx, b.dy, -_half),
          _point(b.dx, b.dy, _half),
          _point(a.dx, a.dy, _half),
        ], true);
      canvas.drawPath(wall, paint);
    }
  }

  // Ring coordinates are (radius, height, normal.z). The chamfers catch
  // light independently of the darker straight wall between them.
  static const _profile = [
    (_radius - 1.2, -_half, -.75),
    (_radius, -_half + 1.1, -.1),
    (_radius, _half - 1.2, .1),
    (_radius - 1.4, _half, .78),
  ];
  static const _sides = 64;
  static final _circle = [
    for (var i = 0; i < _sides; i++)
      Offset.fromDirection(2 * math.pi * i / _sides),
  ];

  void _edge(Canvas canvas) {
    final count = _profile.length * _sides;
    final xy = Float32List(2 * count);
    final colors = Int32List(count);
    final indices = Uint16List(6 * (count - _sides));
    for (var row = 0; row < _profile.length; row++) {
      final (r, z, nz) = _profile[row];
      final radial = math.sqrt(1 - nz * nz);
      for (var i = 0; i < _sides; i++) {
        final k = row * _sides + i;
        final u = _circle[i];
        final p = _point(r * u.dx, r * u.dy, z);
        xy[2 * k] = p.dx;
        xy[2 * k + 1] = p.dy;
        final nx = radial * u.dx, ny = radial * u.dy;
        final diffuse = nx * light.x + ny * light.y + nz * light.z;
        final spec = nx * halfway.x + ny * halfway.y + nz * halfway.z;
        // A small amount of reflected desk light reaches the shaded rim.
        final l =
            .34 +
            .10 * nz +
            .66 * math.max(0.0, diffuse) +
            .13 * math.max(0.0, -diffuse);
        final s = math.pow(math.max(0.0, spec), 32);
        colors[k] =
            0xff000000 |
            ((137 * l + 105 * s).round() << 16) |
            ((102 * l + 101 * s).round() << 8) |
            (60 * l + 78 * s).round();
      }
    }
    var n = 0;
    for (var i = 0; i < count - _sides; i++) {
      final j = (i + 1) % _sides == 0 ? i + 1 - _sides : i + 1;
      final a = 2 * i, b = 2 * j, c = 2 * (i + _sides);
      if ((xy[b] - xy[a]) * (xy[c + 1] - xy[a + 1]) <=
          (xy[b + 1] - xy[a + 1]) * (xy[c] - xy[a])) {
        continue;
      }
      indices[n++] = i;
      indices[n++] = j;
      indices[n++] = i + _sides;
      indices[n++] = j;
      indices[n++] = j + _sides;
      indices[n++] = i + _sides;
    }
    final rim = ui.Vertices.raw(
      ui.VertexMode.triangles,
      xy,
      colors: colors,
      indices: Uint16List.sublistView(indices, 0, n),
    );
    canvas.drawVertices(rim, BlendMode.src, Paint());
    rim.dispose();
  }

  @override
  bool shouldRepaint(_CoinMetal old) => old.coin != coin || old.t != t;
}
