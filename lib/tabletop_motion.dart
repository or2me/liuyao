import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'ritual_pose.dart';

const coinMotion = Duration(milliseconds: 760);
const impactPhases = [0.35, 0.56, 0.68];
const releaseLead = Duration(milliseconds: 300);

// The three loading strokes, hand travel and rattle cues share frame time.
// Input samples control intensity only. They never reset the oscillation.
abstract final class ShakeTrack {
  static const load = RitualMotion.load;
  static Duration entryAt(int index) =>
      Duration(milliseconds: 167 + index * 43);
}

// Source-photo coordinates. All scenery, moving hands and projected money
// share the same camera crop, independent of the phone's aspect ratio.
const tableSize = Size(2336, 1752);
const shellMouth = Offset(1044, 502);
const tableRests = [Offset(1182, 716), Offset(1340, 821), Offset(1440, 690)];

final class CoinToss {
  CoinToss(List<bool> faces, math.Random random) {
    // The longest throw clears the throat first. Keep ledger order
    // independent from the order of release.
    var at = Duration.zero;
    exits = List.generate(faces.length, (i) {
      if (i > 0) at += Duration(milliseconds: 112 + random.nextInt(9));
      return at;
    }, growable: false);
    coins = List.generate(faces.length, (index) {
      return TossedCoin._(
        index: index,
        showsBack: faces[index],
        offset: exits[faces.length - index - 1],
        landing: Offset(
          0.22 + 0.28 * index + (random.nextDouble() - 0.5) * 0.058,
          0.75 + (random.nextDouble() - 0.5) * 0.11,
        ),
        startingX: 0.5 + (index - 1) * 0.055,
        yaw: (random.nextDouble() - 0.5) * 0.68,
        turns: 1 + random.nextInt(2),
        spinDirection: random.nextBool() ? 1 : -1,
      );
    }, growable: false);
    impacts =
        [
          for (var coinIndex = 0; coinIndex < coins.length; coinIndex++)
            for (var phase = 0; phase < impactPhases.length; phase++)
              CoinImpact(
                coinIndex,
                phase,
                coins[coinIndex].offset + coinMotion * impactPhases[phase],
              ),
        ]..sort((a, b) {
          final order = a.at.compareTo(b.at);
          return order == 0 ? a.coinIndex.compareTo(b.coinIndex) : order;
        });
  }

  late final List<Duration> exits;
  late final List<TossedCoin> coins;
  late final List<CoinImpact> impacts;

  Duration get duration => exits.last + coinMotion;

  static double diameterFor(double sceneWidth, double sceneHeight) =>
      math.min(72, math.min(sceneWidth * 0.165, sceneHeight * 0.2));
}

final class CoinImpact {
  const CoinImpact(this.coinIndex, this.phase, this.at);

  final int coinIndex;
  final int phase;
  final Duration at;
}

final class TossedCoin {
  const TossedCoin._({
    required this.index,
    required this.showsBack,
    required this.offset,
    required this.landing,
    required this.startingX,
    required this.yaw,
    required this.turns,
    required this.spinDirection,
  });

  final int index;
  final bool showsBack;
  final Duration offset;
  final Offset landing;
  final double startingX;
  final double yaw;
  final int turns;
  final int spinDirection;

  double progress(Duration elapsed) =>
      ((elapsed - offset).inMicroseconds / coinMotion.inMicroseconds).clamp(
        0.0,
        1.0,
      );

  Offset groundPosition(double progress) {
    final travel = Curves.easeInOut.transform(
      (progress / impactPhases.first).clamp(0.0, 1.0),
    );
    return Offset.lerp(Offset(startingX, 0.43), landing, travel)!;
  }

  Offset get tableRest =>
      tableRests[index] +
      Offset((landing.dx - .22 - .28 * index) * 400, (landing.dy - .75) * 210);

  // Project the in-plane component of a throw. Momentum is lost at
  // each edge contact. The short skid at the end eases to zero speed.
  Offset tablePosition(double t) {
    final start = shellMouth + const Offset(0, 145);
    const distances = [0.0, .737, .919, .978, 1.0];
    var t0 = 0.0, i = 0;
    for (final end in const [...impactPhases, 1.0]) {
      if (t <= end) {
        final u = (t - t0) / (end - t0);
        final slide = i == 3 ? u * (2 - u) : u;
        final d = distances[i] + (distances[i + 1] - distances[i]) * slide;
        return Offset.lerp(start, tableRest, d)!;
      }
      t0 = end;
      i++;
    }
    return tableRest;
  }

  // Gravity acts from a lip 145 screen units above the wood. The apex
  // of a bounce scales with its flight time squared.
  double projectedLift(double t) {
    if (t < impactPhases.first) {
      final u = t / impactPhases.first;
      return 145 * (1 - u) * (1 + .86 * u);
    }
    for (var i = 1; i < impactPhases.length; i++) {
      final a = impactPhases[i - 1], b = impactPhases[i];
      if (t < b) {
        final u = (t - a) / (b - a);
        final ratio = (b - a) / impactPhases.first;
        return 145 * .86 * ratio * ratio * u * (1 - u);
      }
    }
    return 0;
  }

  // The airborne arcs are projected upward from the coin's ground position.
  double lift(double progress) {
    if (progress < impactPhases[0]) {
      final travel = progress / impactPhases[0];
      return 0.10 * (1 - travel) * (1 + 2.5 * travel);
    }
    if (progress < impactPhases[1]) {
      return _bounce(progress, impactPhases[0], impactPhases[1], 0.064);
    }
    if (progress < impactPhases[2]) {
      return _bounce(progress, impactPhases[1], impactPhases[2], 0.023);
    }
    return 0;
  }

  double rotation(double progress) {
    final finalRotation = (2 * turns + (showsBack ? 0 : 1)) * math.pi;
    final turnsToTable = finalRotation - 1.46;
    final a = impactPhases.first, b = impactPhases[1], c = impactPhases.last;
    final angle = progress < a
        ? turnsToTable * (progress / a)
        : progress < b
        ? turnsToTable + 1.94 * (progress - a) / (b - a)
        : progress < c
        ? finalRotation + .48 - .64 * (progress - b) / (c - b)
        : finalRotation -
              .16 *
                  math.cos((progress - c) * 29) *
                  math.pow((1 - progress) / (1 - c), 3);
    return spinDirection * angle;
  }

  bool visibleBack(double progress) => math.cos(rotation(progress)) >= 0;

  double scale(double progress) => 1 + 0.4 * (lift(progress) / 0.1225);

  double _bounce(double progress, double start, double end, double peak) {
    final t = (progress - start) / (end - start);
    return 4 * peak * t * (1 - t);
  }
}
