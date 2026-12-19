part of 'tabletop.dart';

// Depth is estimated offline at the same camera angle as the colour plate.
// +Z faces the lens. A rigid grip preserves the contact between the pads
// and the scutes. The only skinning band is below each wrist.
const _sealed = AssetImage('assets/tabletop/sealed.png');
const _tipping = AssetImage('assets/tabletop/tipping.png');
const _lens = 2180.0;
const _gripPivot = Offset(719, 361);
const _lipPivot = Offset(1040, 505);
const _deskPivot = Offset(1164, 1118);

// In the grip plate the wrists lie below the thumbs and closer to the lens.
// Both palms bear on the same rigid shell. Rotate about their common axis.
Vector3 _wrist(int side) => Vector3(side * 321.0, 230, 136);

double _smooth(double t) {
  final x = t.clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

final _surfaces = <String, _Relief>{};

Future<void> _loadSurface(String name) async {
  if (_surfaces.containsKey(name)) return;
  final bytes = await rootBundle.load(name);
  _surfaces.putIfAbsent(
    name,
    () => _Relief(
      Float32List.fromList(Float32List.sublistView(bytes)),
      name.endsWith('tipping.depth'),
    ),
  );
}

Future<void> preloadTabletop(String name, BuildContext context) =>
    name.endsWith('.depth')
    ? _loadSurface(name)
    : precacheImage(AssetImage(name), context);

Vector3 _ray(Offset uv, double z) {
  final s = 1 - z / _lens;
  return Vector3(uv.dx * s, uv.dy * s, z);
}

class _Shot {
  _Shot.grip(RitualPose pose, double grip, int? ms) : tipping = false {
    final toss = ms != null;
    final after = toss && ms >= 0;
    final lift = after
        ? 0.0
        : toss
        ? 1.0
        : RitualMotion.pickup(grip);
    // Let the forearms lead the pickup by a few degrees of wrist flexion.
    // As lift reaches 1, d(raising)/d(lift) reaches zero and the wrist
    // takes over the full incoming speed without a snap at the first stroke.
    final lead = lift * lift * lift * lift * (1 - lift);
    final raising = lift + lead;
    if (lead > 0) {
      pose = RitualPose(
        pose.travel + lead * RitualMotion.reach / RitualMotion.amplitude,
        pose.roll,
        pose.cuff,
        pose.velocity,
      );
    }
    scale = 1.30 + .196 * raising;
    final stroke = pose.travel;
    final reach = toss && !after
        ? _smooth((ms + releaseLead.inMilliseconds) / 130)
        : 0.0;
    final wrist = _wrist(0);
    final swing = Matrix4.identity()
      ..rotateZ(-.036 + pose.roll + .095 * reach)
      ..rotateY(-.017 * raising - .055 * reach)
      ..rotateX(.035 * raising)
      ..translateByDouble(0, wrist.y, wrist.z, 1)
      ..rotateX(pose.pitch)
      ..translateByDouble(0, -wrist.y, -wrist.z, 1);
    final shoulder = _ray(
      Offset(-23 * reach, -RitualMotion.reach * raising / scale - 24 * reach),
      raising * 152,
    );
    // The forearms follow only a small part of the stroke. Counter the
    // lateral drift from roll, leaving the wrist arc free in Y and Z.
    shoulder.x -= swing.getTranslation().x;
    shoulder.y += 14.5 * stroke;
    shoulder.z -= 9 * stroke;
    origin = _deskPivot;
    root = Matrix4.translation(shoulder)..multiply(swing);
    angle = pose.pitch + .069 * raising;
    pressure = (raising * .7 + stroke.abs() * .3).clamp(0, 1);
    left = _hinge(-1, raising, pose.cuff);
    right = _hinge(1, raising, pose.cuff, extend: reach * 105);
    final sweep = toss || grip == 1 ? 0.0 : 20 * math.sin(grip * 2.27);
    blur = (pose.velocity.abs() + sweep) * .15;
    shade = .60 + raising * .44 - stroke * .12;
  }

  _Shot.pour(int ms) : tipping = true, scale = .925 {
    // Cut on the downstroke. The lip stops at the release point while
    // the three coins clear it, then rises in a short follow-through.
    final tip = 1 - _smooth((ms + 195) / 208);
    final recoil = _smooth((ms - 272) / 410);
    final swing = _smooth((ms - 310) / 640);
    origin = shellMouth;
    root =
        Matrix4.translationValues(
            -54 * tip - 156 * swing,
            -133 * tip - 41 * recoil + 34 * swing,
            54 * tip - 28 * swing,
          )
          ..rotateZ(-.24 * tip + .049 - .18 * recoil)
          ..rotateX(-.05 * tip + .065 * recoil)
          ..rotateY(.07 * tip - .027 * recoil);
    pressure = 0;
    angle = .052 - tip * .1;
    blur = 2.7 * tip * (1 - tip) + 1.8 * recoil * (1 - recoil);
    shade = .83 + tip * .22;
  }

  final bool tipping;
  late final double scale;
  late final Offset origin;
  late final Matrix4 root;
  late final Matrix4 left, right;
  late final double pressure, angle, blur, shade;

  // Rotate the forearm around a mobile elbow, without scaling its length.
  Matrix4 _hinge(int side, double raising, double follow, {double extend = 0}) {
    final wrist = _wrist(side);
    final elbow = Vector3(side * 614.0, 667, 465);
    final joint = root.transformed3(wrist);
    final target =
        elbow +
        Vector3(side * raising * 147 + extend, 7 * follow, -11 * follow);
    final q = Quaternion.fromTwoVectors(elbow - wrist, target - joint);
    return Matrix4.translation(joint)
      ..setRotation(q.asRotationMatrix())
      ..translateByDouble(-wrist.x, -wrist.y, -wrist.z, 1);
  }

  Offset project(Vector3 point) {
    final s = scale * _lens / (_lens - point.z);
    return Offset(origin.dx + point.x * s, origin.dy + point.y * s);
  }

  Offset get center => project(root.getTranslation());
}

// The cash passes in front of the lower lip but behind the dorsal rim.
// Points follow the upper edge of the aperture in the pouring camera.
class _Aperture extends CustomClipper<Path> {
  _Aperture(this.shot);
  final _Shot shot;

  @override
  Path getClip(Size size) {
    final points = <Offset>[Offset.zero.translate(0, size.height)];
    for (final p in const [
      Offset(-100, 970),
      Offset(916, 611),
      Offset(952, 571),
      Offset(996, 550),
      Offset(1050, 531),
      Offset(1100, 506),
      Offset(1140, 493),
      Offset(1175, 492),
      Offset(1200, 509),
      Offset(1380, 410),
      Offset(2200, -100),
    ]) {
      points.add(shot.project(shot.root.transformed3(_ray(p - _lipPivot, 0))));
    }
    points.addAll([Offset(size.width, 0), Offset(size.width, size.height)]);
    return Path()..addPolygon(points, true);
  }

  @override
  bool shouldReclip(_Aperture oldClipper) => oldClipper.shot != shot;
}

class _Relief {
  // The estimated depth drops sharply into the gap under the shell. Keep
  // the lower scutes on a convex surface and ease into the heel of the hand
  // so this boundary cannot pull a point out of the skin as the wrist bends.
  static double _gripDepth(Offset uv, double depth) {
    final x = uv.dx.abs(), y = uv.dy;
    final rim =
        _smooth((y - 22) / 96) *
        (1 - _smooth((y - 146) / 54)) *
        (1 - _smooth((x - 130) / 72));
    final dome = -.0035 * y * y - .00085 * x * x;
    final heel = _smooth((y - 109) / 130) * _smooth((x - 108) / 100);
    final incline = 156 * _smooth((y + 86) / 345) * _smooth((x - 120) / 200);
    return depth +
        rim * (dome - depth) +
        heel * math.max(0.0, -25 - depth) +
        incline;
  }

  _Relief(Float32List depth, bool tipping) {
    final anchor = tipping ? _lipPivot : _gripPivot;
    final scale = tipping ? 431.0 : 555.0;
    // Limit depth gradients at occlusion boundaries. Large monocular jumps
    // at a thumb or cuff would otherwise fold the triangles through the skin.
    final buffer = Float32List(count);
    for (var pass = 0; pass < 7; pass++) {
      for (var k = 0; k < count; k++) {
        var acc = 0.0, weight = 0.0;
        for (final offset in const [0, -1, 1, -cols, cols]) {
          final n = k + offset;
          if (n < 0 ||
              n >= count ||
              (n % cols - k % cols).abs() > 1 ||
              depth[n] == 0) {
            continue;
          }
          acc += depth[n];
          weight++;
        }
        buffer[k] = weight == 0 ? 0 : acc / weight;
      }
      depth.setAll(0, buffer);
    }
    final zero = tipping ? .364 : .338;
    for (var k = 0; k < depth.length; k++) {
      final i = k % cols, j = k ~/ cols;
      final x = 1448.0 * i / (cols - 1), y = 1086.0 * j / (rows - 1);
      uv[2 * k] = x;
      uv[2 * k + 1] = y;
      // Calibrate depth along the original ray, preserving the neutral grip.
      final local = Offset(x, y) - anchor;
      final z = (depth[k] - zero) * scale;
      final p = _ray(local, tipping ? z : _gripDepth(local, z));
      points.add(p);
      final arm = tipping
          ? 0.0
          : _smooth((y - 538 + (p.x.abs() - 321) * .45) / 150);
      armWeight[k] = arm;
      // Grip compression is confined to the first thumb joint.
      final thumbX = (p.x.abs() - 162) / 63;
      final thumbY = (p.y + 12) / 59;
      padWeight[k] = tipping ? 0 : math.exp(-thumbX * thumbX - thumbY * thumbY);
      if (i > 0 && j > 0) {
        final n = 6 * ((j - 1) * (cols - 1) + i - 1);
        index[n] = k - cols - 1;
        index[n + 1] = k - cols;
        index[n + 2] = k - 1;
        index[n + 3] = k - cols;
        index[n + 4] = k;
        index[n + 5] = k - 1;
      }
    }
    // Smooth macro normals suppress implausible changes in the highlights
    // at depth discontinuities such as the edge of a fingernail.
    for (var k = 0; k < count; k++) {
      final l = points[math.max(k - 2 * cols, 0)];
      final r = points[math.min(k + 2 * cols, count - 1)];
      slope[k] = ((r.z - l.z) / 40).clamp(-1, 1);
    }
  }

  static const cols = 145, rows = 110, count = cols * rows;
  final points = <Vector3>[];
  final uv = Float32List(count * 2);
  final index = Uint16List(6 * (cols - 1) * (rows - 1));
  final armWeight = Float32List(count);
  final padWeight = Float32List(count);
  final slope = Float32List(count);

  void paint(Canvas canvas, ui.ImageShader texture, _Shot shot) {
    final p = Vector3.zero(), q = Vector3.zero();
    final screen = Float32List(count * 2);
    final colors = Int32List(count);
    for (var k = 0; k < count; k++) {
      final rest = points[k];
      p.setFrom(rest);
      final flex = shot.pressure * padWeight[k];
      p.x -= p.x.sign * 2.3 * flex;
      p.y += 3.5 * flex;
      p.z -= 3 * flex;
      shot.root.transform3(p);
      final w = armWeight[k];
      if (w > 0) {
        (rest.x < 0 ? shot.left : shot.right).transform3(q..setFrom(rest));
        p.scale(1 - w);
        p.addScaled(q, w);
      }
      final s = shot.scale * _lens / (_lens - p.z);
      screen[2 * k] = shot.origin.dx + p.x * s;
      screen[2 * k + 1] = shot.origin.dy + p.y * s;
      final intensity =
          (.938 + shot.angle * (.37 - .46 * slope[k]) - .035 * flex).clamp(
            .75,
            1.0,
          );
      final l = (255 * intensity).round();
      colors[k] = 0xff000000 | (l << 16) | (l << 8) | l;
    }
    final mesh = ui.Vertices.raw(
      ui.VertexMode.triangles,
      screen,
      textureCoordinates: uv,
      colors: colors,
      indices: index,
    );
    // Project the actual outline onto the wood. Its penumbra separates
    // from the fingers as they lift into the window light.
    final d = shot.shade;
    canvas.save();
    canvas.translate(77 * d, 154 * d);
    final b = shot.center;
    canvas.translate(b.dx, b.dy);
    canvas.scale(1 - .050 * d);
    canvas.translate(-b.dx, -b.dy);
    canvas.saveLayer(
      null,
      Paint()
        ..imageFilter = ui.ImageFilter.blur(sigmaX: 42 * d, sigmaY: 38 * d),
    );
    canvas.drawVertices(
      mesh,
      BlendMode.modulate,
      Paint()
        ..shader = texture
        ..colorFilter = ColorFilter.mode(
          Color.fromRGBO(17, 8, 2, .70 - .17 * d),
          BlendMode.srcIn,
        ),
    );
    canvas.restore();
    canvas.restore();
    canvas.drawVertices(mesh, BlendMode.modulate, Paint()..shader = texture);
    mesh.dispose();
  }
}

class _Hands extends StatefulWidget {
  const _Hands(this.shot, {super.key});
  final _Shot shot;

  @override
  State<_Hands> createState() => _HandsState();
}

class _HandsState extends State<_Hands> {
  final _textures = <AssetImage, ui.ImageShader>{};
  final _listeners = <ImageStream, ImageStreamListener>{};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listeners.isNotEmpty) return;
    for (final asset in [_sealed, _tipping]) {
      final name = asset.assetName.replaceFirst('.png', '.depth');
      if (!_surfaces.containsKey(name)) {
        _loadSurface(name).then((_) {
          if (mounted) setState(() {});
        });
      }
      final stream = asset.resolve(createLocalImageConfiguration(context));
      final listener = ImageStreamListener((info, sync) {
        _textures[asset]?.dispose();
        _textures[asset] = ui.ImageShader(
          info.image,
          TileMode.clamp,
          TileMode.clamp,
          Matrix4.identity().storage,
          filterQuality: FilterQuality.medium,
        );
        info.dispose();
        if (!sync) setState(() {});
      });
      _listeners[stream] = listener;
      stream.addListener(listener);
    }
  }

  @override
  void dispose() {
    _listeners.forEach((stream, listener) => stream.removeListener(listener));
    for (final texture in _textures.values) {
      texture.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shot = widget.shot;
    final asset = shot.tipping ? _tipping : _sealed;
    final texture = _textures[asset],
        surface = _surfaces[asset.assetName.replaceFirst('.png', '.depth')];
    if (texture == null || surface == null) return const SizedBox.shrink();
    return RepaintBoundary(
      child: ImageFiltered(
        enabled: shot.blur > .38,
        imageFilter: ui.ImageFilter.blur(
          sigmaX: shot.blur * .23,
          sigmaY: shot.blur,
        ),
        child: CustomPaint(
          key: ValueKey(shot.tipping ? 'pouring-hand' : 'vertical-stroke'),
          painter: _HandsPainter(shot, texture, surface),
        ),
      ),
    );
  }
}

Offset renderedShellCenter(CustomPainter painter) =>
    (painter as _HandsPainter).shot.center;

Offset renderedWristCenter(CustomPainter painter) {
  final shot = (painter as _HandsPainter).shot;
  return (shot.project(shot.left.transformed3(_wrist(-1))) +
          shot.project(shot.right.transformed3(_wrist(1)))) /
      2;
}

class _HandsPainter extends CustomPainter {
  const _HandsPainter(this.shot, this.texture, this.surface);
  final _Shot shot;
  final ui.ImageShader texture;
  final _Relief surface;

  @override
  void paint(Canvas canvas, Size size) => surface.paint(canvas, texture, shot);

  @override
  bool shouldRepaint(_HandsPainter old) =>
      old.texture != texture || old.shot != shot;
}
