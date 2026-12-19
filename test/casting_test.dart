import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/casting.dart';

void main() {
  _testCasting('自动续掷保留已录各爻并逐次入盘，后台不补写未抽出的轮次', (harness) async {
    final controller = harness.controller;
    await harness.shake();
    await harness.tick(300);
    controller.settle(controller.pending!.id);
    final first = controller.lines.single;
    expect(first.automatic, isFalse);
    controller.finishAutomatically();
    await harness.tick(CastingController.automaticLeadTime.inMilliseconds);
    final second = controller.pending!;
    expect(second.automatic, isTrue);
    controller.suspend();
    controller.resume();
    await harness.tick(500);
    expect(controller.lines, [first, second]);
    expect(controller.pending, isNull);
    controller.finishAutomatically();
    for (var i = 2; i < 6; i++) {
      await harness.tick(CastingController.automaticLeadTime.inMilliseconds);
      final roll = controller.pending!;
      controller.settle(roll.id);
      controller.settle(roll.id);
    }
    await harness.tick(500);
    expect(controller.lines, hasLength(6));
    expect(controller.pending, isNull);
    expect(controller.automatic, isFalse);
  });

  _testCasting('占事确认前，摇动、长按和自动补掷均不抽钱', (harness) async {
    final controller = harness.controller;
    controller.setInputEnabled(false);
    controller.suspend();
    controller.resume();
    await harness.shake();
    controller.beginHold();
    controller.finishAutomatically();
    await harness.tick(1500);
    controller.endHold();
    expect(controller.charge, 0);
    expect(controller.holding, isFalse);
    expect(controller.automatic, isFalse);
    expect(harness.pulses, isEmpty);
    expect(harness.started, isEmpty);

    controller.setInputEnabled(true);
    await harness.shake();
    await harness.tick(300);
    expect(harness.started, [controller.pending]);
  });
  test('三枚钱的背面各记三、字面各记二，并保留抽取时的钱面', () {
    for (var backs = 0; backs <= 3; backs++) {
      final coins = List.generate(3, (index) => index < backs);
      final result = CastResult(id: backs, coins: coins);
      expect(result.value, 6 + backs);
      final firstCoin = coins.first;
      coins[0] = !firstCoin;
      expect(result.coins.first, firstCoin);
      expect(() => result.coins[0] = !firstCoin, throwsUnsupportedError);
    }
  });

  test('六十四卦完整，自下而上定位，且只翻转老阴与老阳', () {
    final names = <String>{};
    for (var mask = 0; mask < 64; mask++) {
      final values = List.generate(6, (i) => mask & (1 << i) == 0 ? 8 : 7);
      final name = hexagramName(values);
      names.add(name);
      expect(hexagramName(values, changed: true), name);
    }
    expect(names, hasLength(64));
    expect(hexagramName([9, 9, 9, 9, 9, 9]), '乾为天');
    expect(hexagramName([9, 9, 9, 9, 9, 9], changed: true), '坤为地');
    expect(hexagramName([6, 6, 6, 6, 6, 6]), '坤为地');
    expect(hexagramName([6, 6, 6, 6, 6, 6], changed: true), '乾为天');
    expect(hexagramName([7, 7, 7, 8, 8, 8]), '地天泰');
    expect(hexagramName([8, 8, 8, 7, 7, 7]), '天地否');
    expect(hexagramName([9, 8, 7, 8, 7, 6]), '水火既济');
    expect(hexagramName([9, 8, 7, 8, 7, 6], changed: true), '风山渐');
    expect(hexagramName([7, 8, 8, 7, 7, 8]), '泽雷随');
    expect(() => hexagramName([7]), throwsArgumentError);
    expect(() => hexagramName([7, 7, 7, 8, 8, 2]), throwsArgumentError);
  });

  _testCasting('摇动强度使用三轴合量和开放阈值，冷却最慢 180 ms、最快 70 ms', (harness) async {
    final controller = harness.controller;
    controller.sample(0, 8, 0);
    controller.sample(double.nan, 0, 0);
    expect(controller.charge, 0);

    controller.sample(0, 8.01, 0);
    expect(harness.pulses.single, closeTo(0.01 / 27, 0.00001));
    await harness.tick(179);
    controller.sample(0, 0, 40);
    expect(controller.charge, 1);
    await harness.tick(1);
    controller.sample(0, 0, 40);
    expect(controller.charge, 2);
    expect(harness.pulses.last, 1.0);

    await harness.tick(69);
    controller.sample(15, 0, 20);
    expect(controller.charge, 2);
    await harness.tick(1);
    controller.sample(15, 0, 20);
    expect(controller.charge, 3);
    expect(harness.pulses.last, closeTo(17 / 27, 0.00001));
  });

  _testCasting('摇满五格，在最后一次超阈值样本起静止 300 ms 后出钱', (harness) async {
    final controller = harness.controller;
    await harness.shake(times: 4);
    await harness.tick(300);
    expect(controller.charge, 4);
    expect(controller.pending, isNull);

    controller.sample(35, 0, 0);
    expect(controller.charge, 5);
    await harness.tick(70);
    controller.sample(21.5, 0, 0);
    expect(controller.charge, 5);
    expect(harness.pulses.last, 0.5);
    await harness.tick(30);
    controller.sample(20, 0, 0);
    expect(harness.pulses, hasLength(6));
    await harness.tick(299);
    controller.sample(8, 0, 0);
    expect(controller.pending, isNull);
    await harness.tick(1);

    final pending = controller.pending!;
    expect(harness.started, [pending]);
    expect(harness.seeds, [_seedTimeMicros ^ 550000]);
    expect(pending.coins, [true, false, true]);
    expect(pending.value, 8);
    expect(controller.charge, 0);
    expect(controller.lines, isEmpty);
  });

  _testCasting('长按独占输入且逐渐加快，满格后仍需松手才出钱', (harness) async {
    final controller = harness.controller;
    controller.beginHold();
    controller.sample(35, 0, 0);
    await harness.tick(179);
    expect(controller.charge, 0);
    await harness.tick(1);
    expect(controller.charge, 1);
    await harness.tick(163);
    expect(controller.charge, 1);
    await harness.tick(1);
    expect(controller.charge, 2);
    await harness.tick(142);
    expect(controller.charge, 3);
    await harness.tick(120);
    expect(controller.charge, 4);
    await harness.tick(98);
    expect(controller.charge, 5);
    expect(harness.pulses, [0.15, 0.35, 0.55, 0.75, 1.0]);
    await harness.tick(70);
    expect(harness.pulses.last, 1.0);
    expect(harness.pulses, hasLength(6));
    expect(controller.pending, isNull);

    controller.endHold();
    expect(harness.started, [controller.pending]);
    expect(harness.seeds, [_seedTimeMicros ^ 380000]);
    expect(controller.holding, isFalse);
  });

  _testCasting('长按接管会取消摇动静止计时，提前松手与手势取消保留进度', (harness) async {
    final controller = harness.controller;
    await harness.shake(times: 2);
    controller.beginHold();
    expect(controller.charge, 2);
    await harness.tick(180);
    expect(controller.charge, 3);
    controller.endHold();
    expect(controller.charge, 3);
    expect(controller.pending, isNull);

    await harness.shake(times: 2);
    expect(controller.charge, 5);
    await harness.tick(299);
    controller.beginHold();
    await harness.tick(1);
    expect(controller.pending, isNull);
    controller.cancelHold();
    controller.endHold();
    await harness.tick(300);
    expect(controller.charge, 5);
    expect(controller.pending, isNull);

    controller.sample(35, 0, 0);
    await harness.tick(300);
    expect(harness.started, [controller.pending]);
  });

  _testCasting('后台清空未完成输入，恢复时只结算一次已经抽出的爻', (harness) async {
    final controller = harness.controller;
    await harness.shake();
    controller.beginHold();
    controller.suspend();
    expect(controller.charge, 0);
    expect(controller.holding, isFalse);
    controller.sample(35, 0, 0);
    await harness.tick(350);
    controller.resume();
    expect(harness.started, isEmpty);

    await harness.shake();
    await harness.tick(300);
    final first = controller.pending!;
    controller
        .resume(); // A redundant foreground event must not skip animation.
    expect(controller.pending, same(first));
    controller.suspend();
    controller.settle(first.id);
    expect(controller.pending, same(first));
    expect(controller.lines, isEmpty);
    controller.resume();
    controller.settle(first.id);
    expect(controller.pending, isNull);
    expect(controller.lines, [first]);

    await harness.shake();
    await harness.tick(300);
    final second = controller.pending!;
    controller.settle(second.id);
    controller.suspend();
    controller.resume();
    expect(controller.lines, [first, second]);
    expect(harness.started, [first, second]);
    expect(harness.seeds, hasLength(2));
  });

  _testCasting('六轮从下往上结算，重置后旧动画标识无法提交新结果', (harness) async {
    final controller = harness.controller;
    final settled = <CastResult>[];
    for (var index = 0; index < 6; index++) {
      await harness.shake();
      await harness.tick(300);
      final result = controller.pending!;
      controller.settle(result.id);
      controller.settle(result.id);
      settled.add(result);
    }
    expect(controller.lines, settled);

    await harness.shake();
    await harness.tick(300);
    controller.beginHold();
    expect(controller.holding, isFalse);
    expect(controller.pending, isNull);
    expect(harness.started, hasLength(6));

    controller.reset();
    await harness.shake();
    await harness.tick(300);
    final result = controller.pending!;
    controller.settle(settled.last.id);
    expect(controller.pending, same(result));
    expect(controller.lines, isEmpty);
    controller.settle(result.id);
    expect(controller.lines, [result]);
  });
}

const _seedTimeMicros = 123456789;

void _testCasting(String name, Future<void> Function(_CastingHarness) body) {
  testWidgets(name, (tester) async {
    final harness = _CastingHarness(tester);
    try {
      await body(harness);
    } finally {
      harness.controller.dispose();
    }
  });
}

class _CastingHarness {
  _CastingHarness(this.tester) {
    final start = tester.binding.clock.now();
    controller = CastingController(
      onPulse: pulses.add,
      onCast: () => started.add(controller.pending!),
      elapsed: () => tester.binding.clock.now().difference(start),
      seedTimeMicros: () => _seedTimeMicros,
      rollCoins: (seed) {
        seeds.add(seed);
        return [true, false, true];
      },
    );
  }

  final WidgetTester tester;
  final pulses = <double>[];
  final started = <CastResult>[];
  final seeds = <int>[];
  late final CastingController controller;

  Future<void> tick(int milliseconds) =>
      tester.pump(Duration(milliseconds: milliseconds));

  Future<void> shake({int times = 5}) async {
    controller.sample(35, 0, 0);
    for (var index = 1; index < times; index++) {
      await tick(70);
      controller.sample(35, 0, 0);
    }
  }
}
