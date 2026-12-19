import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liu_yao/tabletop_feedback.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'the cast recordings are available through the Flutter asset bundle',
    () async {
      for (final name in [
        'entry',
        'up',
        'down',
        'lift',
        'drop',
        'exit',
        'wood',
        'wood2',
        'wood3',
      ]) {
        final sample = await rootBundle.load('assets/audio/cues/$name.wav');
        expect(sample.getUint32(0), 0x52494646); // RIFF
        expect(sample.getUint32(8), 0x57415645); // WAVE
        expect(sample.lengthInBytes, greaterThan(44));
      }
    },
  );

  test('each contact has its own sound and bounces get quieter', () {
    final events = <(String, double)>[];
    final feedback = TabletopFeedback(
      onCue: (name, volume, _) => events.add((name, volume)),
    );
    addTearDown(feedback.dispose);
    for (var i = 0; i < 4; i++) {
      feedback.shake(.55, turn: i);
    }
    for (var i = 0; i < 3; i++) {
      for (var phase = 0; phase < 3; phase++) {
        feedback.contact(phase, 0, coinIndex: i);
      }
    }
    expect(events.map((e) => e.$1), [
      'up',
      'down',
      'lift',
      'drop',
      for (final hit in ['wood', 'wood2', 'wood3']) ...[hit, hit, hit],
    ]);
    expect(events[4].$2, greaterThan(events[5].$2));
    expect(events[5].$2, greaterThan(events[6].$2));
    feedback.muted = true;
    feedback.shake(.7);
    feedback.pour();
    feedback.contact(0, 0);
    expect(events, hasLength(13));
  });

  test('muting sound preserves shake and landing haptics', () {
    final calls = <Object?>[];
    final messenger = binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final feedback = TabletopFeedback()..muted = true;
    addTearDown(feedback.dispose);

    feedback.entry();
    feedback.shake(0.15);
    feedback.shake(0.55);
    feedback.shake(0.9);
    feedback.pour();
    feedback.contact(0, 0);

    expect(feedback.muted, isTrue);
    expect(calls, [
      'HapticFeedbackType.selectionClick',
      'HapticFeedbackType.lightImpact',
      'HapticFeedbackType.mediumImpact',
      'HapticFeedbackType.lightImpact',
    ]);
  });
}
