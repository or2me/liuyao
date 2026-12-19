import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/casting.dart';
import 'package:liu_yao/tabletop_motion.dart';
import 'package:liu_yao/ritual_pose.dart';

void main() {
  test('the loading lift and the first shake share position and velocity', () {
    const dt = Duration(microseconds: 25);
    final before = RitualMotion.pickup(
      1 - dt.inMicroseconds / ShakeTrack.load.inMicroseconds,
    );
    final after = RitualMotion.at(ShakeTrack.load + dt);
    final v0 = RitualMotion.reach * (before - 1);
    final v1 = RitualMotion.amplitude * after.travel;
    expect(v0, lessThan(0));
    expect(v1, closeTo(v0, 0.0001));
    expect(RitualMotion.pickup(0), 0);
    expect(RitualMotion.pickup(1), 1);
  });

  test('each new coin clears the throat behind the longer throw', () {
    for (var seed = 0; seed < 100; seed++) {
      final cast = CoinToss([false, true, false], math.Random(seed));
      for (var i = 0; i < 2; i++) {
        final next = cast.coins[i], first = cast.coins[i + 1];
        final t = first.progress(next.offset);
        final position =
            first.tablePosition(t) - Offset(0, first.projectedLift(t));
        expect((position - shellMouth).distance, greaterThan(110));
        expect(first.tableRest.dx, greaterThan(next.tableRest.dx));
      }
    }
  });

  test(
    'coins enter before the first lift and automatic casts have two turns',
    () {
      for (var i = 0; i < 3; i++) {
        final entry = ShakeTrack.entryAt(i);
        expect(entry, lessThan(ShakeTrack.load));
        if (i > 0) expect(entry, greaterThan(ShakeTrack.entryAt(i - 1)));
      }
      final release = CastingController.automaticLeadTime;
      expect(RitualMotion.turns(release - const Duration(milliseconds: 50)), 2);
      expect(RitualMotion.turns(release), 2);
    },
  );

  test('wrist leads the cuff and release preserves the incoming velocity', () {
    final mid = RitualMotion.turnAt(0) + const Duration(milliseconds: 78);
    final pose = RitualMotion.at(mid);
    expect(pose.velocity, greaterThan(0));
    expect(pose.cuff, lessThan(pose.travel));
    final fraction = 1 / RitualMotion.settleTime.inMicroseconds;
    final speed = (pose.settle(fraction).travel - pose.travel) * 1e6;
    expect(speed, closeTo(pose.velocity, .001));
    final angularSpeed = (pose.settle(fraction).pitch - pose.pitch) * 1e6;
    final incoming =
        (pose.pitch -
            RitualMotion.at(mid - const Duration(microseconds: 1)).pitch) *
        1e6;
    expect(angularSpeed, closeTo(incoming, .001));
    expect(pose.settle(1), RitualPose.rest);
    expect(
      RitualMotion.turnAt(1) - RitualMotion.turnAt(0),
      isNot(RitualMotion.turnAt(2) - RitualMotion.turnAt(1)),
    );
  });

  test('the rattle count advances exactly at alternating vertical extrema', () {
    const delta = Duration(milliseconds: 1);
    expect(RitualMotion.at(Duration.zero), RitualPose.rest);
    expect(RitualMotion.at(ShakeTrack.load), RitualPose.rest);
    for (var i = 0; i < 400; i++) {
      final at = RitualMotion.turnAt(i);
      expect(RitualMotion.turns(at - delta), i);
      expect(RitualMotion.turns(at), i + 1);
      final peak = RitualMotion.at(at);
      expect(peak.velocity, closeTo(0, 1e-8));
      expect(peak.travel.sign, i.isEven ? -1 : 1);
      expect(peak.pitch.sign, peak.travel.sign);
      expect(peak.pitch.abs(), inInclusiveRange(.12, .25));
      expect(
        RitualMotion.at(at - delta).travel.abs(),
        lessThan(peak.travel.abs()),
      );
      expect(
        RitualMotion.at(at + delta).travel.abs(),
        lessThan(peak.travel.abs()),
      );
    }
  });

  test('projected cash clears the seal, fingers and neighboring coins', () {
    for (var seed = 0; seed < 100; seed++) {
      final coins = CoinToss([false, true, false], math.Random(seed)).coins;
      for (var i = 0; i < coins.length; i++) {
        final coin = coins[i];
        final rest = coin.tableRest;
        expect(
          coin.tablePosition(0) - Offset(0, coin.projectedLift(0)),
          shellMouth,
        );
        expect(coin.tablePosition(1), rest);
        expect(rest.dy - 56, greaterThan(511));
        expect(rest.dy + 56, lessThan(910));
        for (final other in coins.take(i)) {
          final offset = rest - other.tableRest;
          expect(Offset(offset.dx, offset.dy / .77).distance, greaterThan(144));
          expect(rest.dx, greaterThan(other.tableRest.dx));
        }
      }
    }
  });

  test('each toss schedules three separate contacts per coin', () {
    final toss = CoinToss([true, false, true], math.Random(4));
    expect(toss.coins.last.offset, Duration.zero);
    expect(toss.coins.reversed.map((c) => c.offset), toss.exits);
    for (var i = 1; i < toss.coins.length; i++) {
      final difference = toss.exits[i] - toss.exits[i - 1];
      expect(difference.inMilliseconds, inInclusiveRange(50, 120));
    }

    expect(toss.impacts, hasLength(9));
    final times = toss.impacts.map((impact) => impact.at).toList();
    expect(times, orderedEquals([...times]..sort()));
    for (var index = 0; index < toss.coins.length; index++) {
      final coin = toss.coins[index];
      final impacts = toss.impacts.where((impact) => impact.coinIndex == index);
      expect(impacts.map((impact) => impact.phase), orderedEquals([0, 1, 2]));
      for (final impact in impacts) {
        final progress = coin.progress(impact.at);
        expect(progress, closeTo(impactPhases[impact.phase], 1e-8));
        expect(coin.lift(progress), closeTo(0, 1e-8));
        expect(coin.projectedLift(progress), closeTo(0, 1e-8));
        expect(coin.projectedLift(progress - .01), greaterThan(0));
        expect(coin.lift(progress - 0.02), greaterThan(0));
        expect(coin.scale(progress), closeTo(1, 1e-8));
        expect(coin.groundPosition(progress), coin.landing);
      }
      expect(coin.scale(impactPhases.first * 0.3), closeTo(1.4, 1e-8));
      expect(coin.lift(0.96), 0);
    }
  });

  test('the settled angle shows the faces drawn for all eight outcomes', () {
    for (var pattern = 0; pattern < 8; pattern++) {
      final faces = [
        for (var bit = 0; bit < 3; bit++) pattern & (1 << bit) != 0,
      ];
      final toss = CoinToss(faces, math.Random(pattern));
      for (var i = 0; i < faces.length; i++) {
        final coin = toss.coins[i];
        final angle = coin.rotation(1);
        final expected = faces[i] ? 0.0 : math.pi;
        expect(coin.visibleBack(0), isTrue);
        expect(coin.visibleBack(1), faces[i]);
        expect(angle % (2 * math.pi), closeTo(expected, 1e-8));
      }
    }
  });

  test(
    'random landing positions fit compact and wide stages with clearance',
    () {
      const stages = [
        Size(272, 235),
        Size(344, 350),
        Size(472, 235),
        Size(472, 515),
      ];
      for (final stage in stages) {
        final diameter = CoinToss.diameterFor(stage.width, stage.height);
        final radius = diameter / 2;
        final bounds = Offset.zero & stage;
        for (var seed = 0; seed < 100; seed++) {
          final coins = CoinToss([true, false, false], math.Random(seed)).coins;
          final centers = [
            for (final coin in coins)
              Offset(
                coin.landing.dx * stage.width,
                coin.landing.dy * stage.height,
              ),
          ];
          for (var i = 0; i < centers.length; i++) {
            final center = centers[i];
            expect(bounds.deflate(radius).contains(center), isTrue);
            expect(center.dy - radius, greaterThan(stage.height * 0.585));
            for (var j = 0; j < i; j++) {
              expect(
                (center - centers[j]).distance,
                greaterThan(1.15 * diameter),
              );
            }
          }
        }
      }
    },
  );
}
