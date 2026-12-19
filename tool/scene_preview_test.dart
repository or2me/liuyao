// ./scripts/test-host.ps1 tool/scene_preview_test.dart
// Add --dart-define=FRAMES=true for the complete 50 fps sequence.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/casting.dart';
import 'package:liu_yao/reading.dart';
import 'package:liu_yao/tabletop.dart';
import 'package:liu_yao/ritual_pose.dart';

void main() {
  testWidgets('无界面案景 · 装钱、封摇、落定', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 832);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      localStorage,
      (call) async => call.method == 'loadSession'
          ? jsonEncode({'question': '试掷', 'lines': []})
          : null,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(localStorage, null));

    const all = bool.fromEnvironment('FRAMES');
    const folder = all ? 'scene' : 'stills';
    final output = Directory(
      Directory.current.path.contains('host-tests-')
          ? '../preview/$folder'
          : 'build/preview/$folder',
    );
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.runAsync(() async {
      await output.create(recursive: true);
      final context = tester.element(find.byType(ScaffoldMessenger));
      final assets = await AssetManifest.loadFromAssetBundle(rootBundle);
      for (final name in assets.listAssets().where(
        (s) => s.startsWith('assets/tabletop/'),
      )) {
        await preloadTabletop(name, context);
      }
    });
    final page = GlobalKey<TabletopPageState>();
    final cues = <Map<String, Object>>[];
    var frame = 0;
    final controller = CastingController(
      onPulse: (v) => page.currentState?.pulse(v),
      onCast: () => page.currentState?.startCast(),
      rollCoins: (_) => [false, true, false],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: TabletopPage(
          key: page,
          controller: controller,
          onSoundCue: (name, volume, pan) => cues.add({
            'at': frame * 20,
            'name': name,
            'volume': volume,
            'pan': pan,
          }),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final scene = find.byKey(const ValueKey('casting-scene'));
    expect(
      find.descendant(of: scene, matching: find.byType(Text)),
      findsNothing,
    );
    final boundary = tester.renderObject<RenderRepaintBoundary>(scene);
    final hold = find.byKey(const ValueKey('hold-to-cast'));
    late TestGesture gesture;
    final heights = <int, double>{};
    final wrists = <double>[];
    for (; frame < 250; frame++) {
      if (frame == 50) {
        gesture = await tester.startGesture(tester.getCenter(hold));
      }
      if (frame == 130) await gesture.up();
      await tester.pump(const Duration(milliseconds: 20));
      if (frame >= 63 && frame < 130) {
        final layer = tester.widget<CustomPaint>(
          find.byKey(const ValueKey('vertical-stroke')),
        );
        final center = renderedShellCenter(layer.painter!);
        expect(center.dx, closeTo(1164, .001));
        heights[frame] = center.dy;
        wrists.add(renderedWristCenter(layer.painter!).dy);
        final elapsed = Duration(milliseconds: (frame - 50) * 20);
        final expected = RitualMotion.turns(elapsed);
        final shake = cues.where(
          (c) => ['up', 'down', 'lift', 'drop'].contains(c['name']),
        );
        expect(shake.length, expected, reason: 'frame $frame');
        if (expected > 0) {
          final cue = RitualMotion.turnAt(expected - 1).inMilliseconds;
          expect(
            (shake.last['at'] as int) - 1000 - cue,
            inInclusiveRange(0, 19),
          );
        }
        for (var i = 0; i < 3; i++) {
          expect(find.byKey(ValueKey('cash-$i')), findsNothing);
        }
      }
      if (!all &&
          ![
            0,
            53,
            56,
            59,
            61,
            62,
            63,
            68,
            69,
            73,
            77,
            82,
            86,
            95,
            121,
            132,
            135,
            136,
            138,
            142,
            145,
            147,
            148,
            149,
            152,
            154,
            157,
            160,
            161,
            164,
            168,
            172,
            178,
            186,
            190,
            195,
            198,
            220,
          ].contains(frame)) {
        continue;
      }
      await tester.runAsync(() async {
        final shot = await boundary.toImage(pixelRatio: 3);
        final data = await shot.toByteData(format: ui.ImageByteFormat.png);
        await File('${output.path}/${frame.toString().padLeft(3, "0")}.png')
            .writeAsBytes(data!.buffer.asUint8List());
        shot.dispose();
      });
    }
    final shellY = heights.values.toList()..sort();
    wrists.sort();
    final shellStroke = shellY.last - shellY.first;
    final wristStroke = wrists.last - wrists.first;
    debugPrint(
      'Vertical travel in scene pixels: shell=$shellStroke wrists=$wristStroke',
    );
    expect(wristStroke, inExclusiveRange(shellStroke * .1, shellStroke * .45));
    for (final cue in cues.where(
      (c) => ['up', 'down', 'lift', 'drop'].contains(c['name']),
    )) {
      final i = (cue['at'] as int) ~/ 20;
      final up = ['up', 'lift'].contains(cue['name']);
      final y = heights[i]!;
      expect(up ? 807 - y : y - 807, greaterThan(46));
      // At 50 fps the sampled extremum can precede its cue by one frame.
      final sampled = (up ? y < heights[i - 1]! : y > heights[i - 1]!)
          ? i
          : i - 1;
      for (final other in [sampled - 1, sampled + 1]) {
        if (heights.containsKey(other)) {
          expect(
            up
                ? heights[sampled]! <= heights[other]!
                : heights[sampled]! >= heights[other]!,
            isTrue,
            reason: 'cue $i, closest turn $sampled, neighbor $other',
          );
        }
      }
    }
    if (all) {
      await tester.runAsync(
        () => File('${output.path}/cues.json').writeAsString(jsonEncode(cues)),
      );
    }
    expect(cues.where((c) => c['name'] == 'entry'), hasLength(3));
    expect(cues.where((c) => c['name'] == 'exit'), hasLength(3));
    expect(
      cues.where((c) => (c['name'] as String).startsWith('wood')),
      hasLength(9),
    );
    expect(
      cues
          .where((c) => ['up', 'down', 'lift', 'drop'].contains(c['name']))
          .map((c) => c['at']),
      [
        for (
          var n = 0;
          n < RitualMotion.turns(const Duration(milliseconds: 1580));
          n++
        )
          1000 + ((RitualMotion.turnAt(n).inMilliseconds + 19) ~/ 20) * 20,
      ],
    );
    expect(controller.lines.single.value, 7);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
