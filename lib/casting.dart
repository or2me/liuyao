import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:liuyao_chart/liuyao_chart.dart'
    show coinValue, timestampWithOffset;

export 'package:liuyao_chart/hexagram.dart' show hexagramName;

class CastResult {
  CastResult({
    required this.id,
    required List<bool> coins,
    this.automatic = false,
  }) : coins = List.unmodifiable(coins),
       value = coinValue([for (final back in coins) back ? '背' : '字']);

  final int id;
  final List<bool> coins;
  final int value;
  final bool automatic;
}

class CastingController extends ChangeNotifier {
  CastingController({
    required this._onPulse,
    required this._onCast,
    this._onAutomaticRound,
    this._inputEnabled = true,
    Duration Function()? elapsed,
    int Function()? seedTimeMicros,
    List<bool> Function(int seed)? rollCoins,
    DateTime Function()? now,
  }) : _elapsed = elapsed ?? _startClock(),
       _now = now ?? DateTime.now,
       _seedTimeMicros = seedTimeMicros ?? _currentTimeMicros,
       _rollCoins = rollCoins ?? _randomCoins;

  static const maxCharge = 5;
  static const maxLines = 6;
  static const automaticLeadTime = Duration(milliseconds: 600);
  static const _shakeThreshold = 8.0;
  static const _shakeRange = 27.0;
  static const _stillness = Duration(milliseconds: 300);
  static const _firstHoldPulse = Duration(milliseconds: 180);
  static const _holdIntensities = [0.15, 0.35, 0.55, 0.75, 1.0];

  final void Function(double intensity) _onPulse;
  final VoidCallback _onCast;
  final VoidCallback? _onAutomaticRound;
  final Duration Function() _elapsed;
  final DateTime Function() _now;
  final int Function() _seedTimeMicros;
  final List<bool> Function(int seed) _rollCoins;

  final List<CastResult> _lines = [];
  CastResult? _pending;
  int _charge = 0;
  double _accumulatedShakeEnergy = 0;
  int _nextResultId = 1;
  bool _holding = false;
  bool _suspended = false;
  bool _automatic = false;
  bool _inputEnabled;
  String? startedAt;
  Duration? _nextShakeAt;
  Timer? _stillnessTimer;
  Timer? _holdTimer;

  List<CastResult> get lines => List.unmodifiable(_lines);
  CastResult? get pending => _pending;
  int get charge => _charge;
  bool get holding => _holding;
  bool get automatic => _automatic;

  bool get _acceptsInput =>
      _inputEnabled &&
      !_suspended &&
      _pending == null &&
      _lines.length < maxLines;

  void setInputEnabled(bool enabled) {
    if (_inputEnabled == enabled) return;
    _inputEnabled = enabled;
    if (!enabled) {
      final hadInput = _charge > 0 || _holding || _automatic;
      _automatic = false;
      _clearInput();
      if (hadInput) notifyListeners();
    }
  }

  /// Adds a sample of linear acceleration in m/s², with gravity removed.
  void sample(double x, double y, double z) {
    if (!_acceptsInput || _holding || _automatic) return;

    final acceleration = math.sqrt(x * x + y * y + z * z);
    if (!acceleration.isFinite || acceleration <= _shakeThreshold) return;

    final now = _elapsed();
    final nextShakeAt = _nextShakeAt;
    if (nextShakeAt != null && now < nextShakeAt) {
      if (_charge == maxCharge) _awaitStillness();
      return;
    }

    final intensity = ((acceleration - _shakeThreshold) / _shakeRange)
        .clamp(0.0, 1.0)
        .toDouble();
    _nextShakeAt = now + _cooldown(intensity);
    final gainedCharge = _storeEnergy(intensity);
    if (_charge == maxCharge) _awaitStillness();
    _onPulse(intensity);
    if (gainedCharge) notifyListeners();
  }

  void beginHold() {
    if (!_acceptsInput || _holding || _automatic) return;
    _stillnessTimer?.cancel();
    _holding = true;
    _holdTimer = Timer(_firstHoldPulse, _pulseHold);
    notifyListeners();
  }

  void endHold() {
    if (!_holding) return;
    _stopHold();
    if (_charge == maxCharge) {
      _cast();
    } else {
      notifyListeners();
    }
  }

  void cancelHold() {
    if (!_holding) return;
    _stopHold();
    notifyListeners();
  }

  void settle(int id) {
    final result = _pending;
    if (_suspended || result == null || result.id != id) return;

    _pending = null;
    _lines.add(result);
    if (_lines.length == maxLines) _automatic = false;
    notifyListeners();
    if (_automatic) _scheduleAutomatic();
  }

  void finishAutomatically() {
    if (!_acceptsInput || _holding || _automatic) return;
    _clearInput();
    _automatic = true;
    _scheduleAutomatic();
    notifyListeners();
  }

  void stopAutomatically() {
    if (!_automatic) return;
    _automatic = false;
    _clearInput();
    notifyListeners();
  }

  void _scheduleAutomatic() {
    _stillnessTimer = Timer(automaticLeadTime, () => _cast(automatic: true));
    _onAutomaticRound?.call();
  }

  void suspend() {
    if (_suspended) return;
    _suspended = true;
    _automatic = false;
    _clearInput();
    notifyListeners();
  }

  void resume() {
    if (!_suspended) return;
    _suspended = false;
    final result = _pending;
    if (result != null) settle(result.id);
  }

  void reset() {
    _clearInput();
    _pending = null;
    _lines.clear();
    _automatic = false;
    startedAt = null;
    notifyListeners();
  }

  void restore(
    String timestamp,
    List<CastResult> lines, {
    CastResult? pending,
  }) {
    if (_lines.isNotEmpty ||
        _pending != null ||
        (lines.isEmpty && pending == null) ||
        lines.length + (pending == null ? 0 : 1) > maxLines) {
      return;
    }
    startedAt = timestamp;
    _lines.addAll(lines);
    _pending = pending;
    final lastId = (pending ?? lines.last).id;
    _nextResultId = math.max(_nextResultId, lastId + 1);
    notifyListeners();
  }

  @override
  void dispose() {
    _clearInput();
    super.dispose();
  }

  void _awaitStillness() {
    _stillnessTimer?.cancel();
    _stillnessTimer = Timer(_stillness, _cast);
  }

  void _pulseHold() {
    final intensity = _holdIntensities[math.min(_charge, maxCharge - 1)];
    final gainedCharge = _storeEnergy(intensity);
    _holdTimer = Timer(_cooldown(intensity), _pulseHold);
    _onPulse(intensity);
    if (gainedCharge) notifyListeners();
  }

  bool _storeEnergy(double intensity) {
    _accumulatedShakeEnergy += intensity;
    if (_charge == maxCharge) return false;
    _charge++;
    return true;
  }

  void _stopHold() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _holding = false;
  }

  void _clearInput() {
    _stopHold();
    _stillnessTimer?.cancel();
    _stillnessTimer = null;
    _nextShakeAt = null;
    _charge = 0;
    _accumulatedShakeEnergy = 0;
  }

  void _cast({bool automatic = false}) {
    if (!_acceptsInput || _holding || (!automatic && _charge != maxCharge)) {
      return;
    }

    final seed = _seedTimeMicros() ^ (_accumulatedShakeEnergy * 100000).toInt();
    _clearInput();
    startedAt ??= timestampWithOffset(_now());
    _pending = CastResult(
      id: _nextResultId++,
      coins: _rollCoins(seed),
      automatic: automatic,
    );
    _onCast();
    notifyListeners();
  }

  static Duration _cooldown(double intensity) =>
      Duration(milliseconds: (180 - 110 * intensity).round());

  static Duration Function() _startClock() {
    final stopwatch = Stopwatch()..start();
    return () => stopwatch.elapsed;
  }

  static int _currentTimeMicros() => DateTime.now().microsecondsSinceEpoch;

  static List<bool> _randomCoins(int seed) {
    final random = math.Random(seed);
    return List.generate(3, (_) => random.nextBool());
  }
}
