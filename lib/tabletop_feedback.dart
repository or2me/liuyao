import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

enum _Sound { entry, up, down, lift, drop, exit, wood, wood2, wood3 }

/// Offline renders use the same sample selection and gain as Android.
typedef SoundCue = void Function(String name, double volume, double pan);

class TabletopFeedback {
  TabletopFeedback({this.onCue});
  final SoundCue? onCue;
  static const _rattles = [_Sound.up, _Sound.down, _Sound.lift, _Sound.drop];
  static const _wood = [_Sound.wood, _Sound.wood2, _Sound.wood3];

  final Map<_Sound, AudioSource> _samples = {};
  final Set<SoundHandle> _voices = {};
  Future<void>? _warming;
  SoundHandle? _rattleVoice;
  bool _muted = false;
  bool _closed = false;

  bool get muted => _muted;

  set muted(bool value) {
    if (_muted == value) return;
    _muted = value;
    if (value) _silence();
  }

  Future<void> warm() => _warming ??= _warmAudio();

  Future<void> _warmAudio() async {
    if (_closed || !Platform.isAndroid) return;
    try {
      final engine = SoLoud.instance;
      if (!engine.isInitialized) await engine.init(bufferSize: 512);
      await Future.wait(_Sound.values.map(_load));
    } on Exception {
      // A missing device or sample can leave audio unavailable for this page.
    } on ArgumentError {
      // A missing platform library does not prevent a cast.
    }
  }

  Future<void> _load(_Sound sound) async {
    final filename = 'assets/audio/cues/${sound.name}.wav';
    final data = await rootBundle.load(filename);
    if (_closed) return;
    final source = await SoLoud.instance.loadMem(
      filename,
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      mode: LoadMode.memory,
    );
    if (_closed) {
      await _release(source);
    } else {
      _samples[sound] = source;
    }
  }

  void entry({int index = 0}) =>
      _play(_Sound.entry, volume: const [.31, .42, .28][index], pan: .10);

  void shake(double strength, {int turn = 0}) {
    if (_closed) return;
    unawaited(switch (strength) {
      < 0.35 => HapticFeedback.selectionClick(),
      <= 0.7 => HapticFeedback.lightImpact(),
      _ => HapticFeedback.mediumImpact(),
    });
    _fadeRattle();
    _rattleVoice = _play(
      _rattles[turn % _rattles.length],
      volume: .45 + .38 * strength,
    );
  }

  void pour() {
    _fadeRattle();
    _play(_Sound.exit, volume: .52, pan: -.09);
  }

  void contact(int phase, double pan, {int coinIndex = 0}) {
    if (_closed) return;
    _play(
      _wood[coinIndex],
      volume: const [.77, .35, .16][phase],
      pan: pan * .55,
    );
    if (phase == 0) unawaited(HapticFeedback.lightImpact());
  }

  SoundHandle? _play(_Sound sound, {required double volume, double pan = 0}) {
    if (_closed || _muted) return null;
    onCue?.call(sound.name, volume, pan);
    final source = _samples[sound];
    if (source == null) return null;
    final engine = SoLoud.instance;
    if (!engine.isInitialized) return null;
    try {
      _voices.removeWhere((handle) => !engine.getIsValidVoiceHandle(handle));
      final handle = engine.play(source, volume: volume, pan: pan);
      _voices.add(handle);
      return handle;
    } on Exception {
      return null;
    }
  }

  void _fadeRattle() {
    final handle = _rattleVoice;
    _rattleVoice = null;
    if (handle == null) return;
    final engine = SoLoud.instance;
    if (!engine.isInitialized || !engine.getIsValidVoiceHandle(handle)) return;
    try {
      const fade = Duration(milliseconds: 12);
      engine.fadeVolume(handle, 0, fade);
      engine.scheduleStop(handle, fade);
    } on Exception {
      unawaited(_stop(handle));
    }
  }

  void halt() => _silence();

  void _silence() {
    _rattleVoice = null;
    if (_voices.isEmpty) return;
    final voices = _voices.toList(growable: false);
    _voices.clear();
    for (final handle in voices) {
      unawaited(_stop(handle));
    }
  }

  Future<void> _stop(SoundHandle handle) async {
    try {
      await SoLoud.instance.stop(handle);
    } on Exception {
      // The handle may have finished while stopping the page.
    }
  }

  void dispose() {
    _closed = true;
    halt();
    for (final source in _samples.values) {
      unawaited(_release(source));
    }
    _samples.clear();
  }

  Future<void> _release(AudioSource source) async {
    try {
      await SoLoud.instance.disposeSource(source);
    } on Exception {
      // The engine may have released a source during shutdown.
    }
  }
}
