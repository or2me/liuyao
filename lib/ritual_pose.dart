import 'dart:math' as math;

class RitualPose {
  const RitualPose(this.travel, this.roll, this.cuff, this.velocity);
  static const rest = RitualPose(0, 0, 0, 0);
  final double travel, roll, cuff, velocity;

  // The shell swings on a short arc about the wrists. The lower half of
  // that arc projects farther, so use a little less flexion on the way down.
  // Deriving the angle from travel also carries angular velocity into settle.
  double get pitch => travel * (.218 - .028 * travel);

  // Hermite return preserves velocity when a hold ends in mid-stroke.
  RitualPose settle(double t) {
    if (t >= 1) return rest;
    final f = 1 - t * t * (3 - 2 * t);
    final seconds = RitualMotion.settleTime.inMilliseconds / 1000;
    final coast = seconds * velocity * t * (1 - t) * (1 - t);
    final speed =
        velocity * (1 - t) * (1 - 3 * t) - travel * 6 * t * (1 - t) / seconds;
    return RitualPose(travel * f + coast, roll * f, cuff * f, speed);
  }
}

// Each knot is a change of direction. Use a single lifting arc starting
// at touch-down, then alternate loaded downstrokes with lighter returns.
abstract final class RitualMotion {
  static const load = Duration(milliseconds: 260);
  static const settleTime = Duration(milliseconds: 200);
  static const first = Duration(milliseconds: 360);
  static const reach = 311.0;
  static const amplitude = 82.0;
  static final _loadFraction = _ease(
    load.inMilliseconds / first.inMilliseconds,
  );
  static final _heightAtFirst = reach * (1 - 1 / _loadFraction) / amplitude;

  static const _beats = <(int, double)>[
    (0, -.87),
    (188, .72),
    (398, -.92),
    (565, .81),
    (752, -.97),
    (933, .84),
    (1154, -.78),
    (1358, .67),
    (1563, -.89),
    (1746, .83),
    (1938, -1),
    (2114, .77),
  ];
  static const _period = 2326;

  static double _ease(double t) => (1 - math.cos(t * math.pi)) * .5;
  static double pickup(double grip) =>
      _ease(grip * load.inMilliseconds / first.inMilliseconds) / _loadFraction;

  static Duration turnAt(int i) =>
      first +
      Duration(
        milliseconds:
            (i ~/ _beats.length) * _period + _beats[i % _beats.length].$1,
      );

  static int turns(Duration elapsed) {
    if (elapsed < first) return 0;
    final ms = (elapsed - first).inMilliseconds;
    return (ms ~/ _period) * _beats.length +
        _beats.takeWhile((beat) => beat.$1 <= ms % _period).length;
  }

  static double _height(int i) =>
      i == 0 ? _heightAtFirst : _beats[i % _beats.length].$2;

  static (double, double) _arc(Duration elapsed) {
    if (elapsed < load) return (0, 0);
    final i = turns(elapsed);
    final start = i == 0 ? Duration.zero : turnAt(i - 1);
    final duration = (turnAt(i) - start).inMicroseconds;
    final u = (elapsed - start).inMicroseconds / duration;
    final a = i == 0 ? reach / amplitude : _height(i - 1);
    final b = _height(i);
    // A small timing bias puts more wrist acceleration into the downstroke.
    final bias = i == 0 ? 0.0 : (i.isOdd ? .115 : -.065);
    final phase = u + bias * u * (1 - u);
    final omega = math.pi * 1e6 * (1 + bias * (1 - 2 * u)) / duration;
    return (
      a + (b - a) * _ease(phase),
      (b - a) * .5 * omega * math.sin(math.pi * phase),
    );
  }

  static RitualPose at(Duration elapsed) {
    if (elapsed <= load) return RitualPose.rest;
    final (y, v) = _arc(elapsed);
    final lag = _arc(elapsed - const Duration(milliseconds: 37)).$1;
    final roll = .012 * y - .006 * lag;
    return RitualPose(y, roll, lag, v);
  }
}
