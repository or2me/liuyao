import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liuyao_chart/liuyao_chart.dart' show buildChart, calendarAt;
import 'package:vector_math/vector_math_64.dart' show Quaternion, Vector3;

import 'casting.dart';
import 'reading.dart';
import 'ritual_pose.dart';
import 'sanqing_bell.dart';
import 'tabletop_feedback.dart';
import 'tabletop_motion.dart';

part 'tabletop_view.dart';
part 'tabletop_score.dart';
part 'tabletop_scene.dart';
part 'tabletop_background.dart';
part 'tabletop_model.dart';
part 'tabletop_cash.dart';

class TabletopPage extends StatefulWidget {
  const TabletopPage({
    super.key,
    required this.controller,
    this.readingRequest = requestReading,
    this.onSoundCue,
  });

  final CastingController controller;
  final ReadingRequest readingRequest;
  final SoundCue? onSoundCue;

  @override
  TabletopPageState createState() => TabletopPageState();
}

class TabletopPageState extends State<TabletopPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final _feedback = TabletopFeedback(onCue: widget.onSoundCue);
  final _random = math.Random();
  late final AnimationController _flight;
  late final AnimationController _shake;
  late final AnimationController _grip;
  late final Listenable _stageMotion;
  _CoinRound? _activeRound;
  _CoinRound? _lastRound;
  _DeskPhase _preparation = _DeskPhase.idle;
  _DeskStyle _style = const _DeskStyle();
  late final Future<void> _styleReady;
  bool _deskToolOpen = false;
  bool _asking = false;
  bool _ready = false;
  bool _restored = false;
  final _sound = ValueNotifier<bool?>(null);
  bool _questionDialogOpen = false;
  bool _resetDialogOpen = false;
  bool _wasHolding = false;
  bool _wasAutomatic = false;
  bool _foreground = true;
  RitualPose _pose = RitualPose.rest;
  double _strength = 0;
  int _turns = 0;
  int _entries = 0;
  int _exits = 0;
  int _nextImpact = 0;
  int? _holdPointer;
  Offset? _holdOrigin;
  double _holdSlop = kTouchSlop;
  Timer? _accessibleRelease;
  Timer? _sceneDelay;
  final _currentRow = GlobalKey();
  Timer? _physicalIdle;
  Timer? _lastLanding;
  Timer? _readingHandoff;
  String? _question;
  String? _timeError;
  String _draftQuestion = '';
  bool _releasedEarly = false;
  bool _readingEntered = false;
  bool _readingOpen = false;
  bool _restoredComplete = false;
  ReadingSession _readingSession = ReadingSession();
  String? _lastSnapshot;

  CastingController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _flight =
        AnimationController(
            vsync: this,
            animationBehavior: AnimationBehavior.preserve,
          )
          ..addListener(_dispatchImpacts)
          ..addStatusListener(_finishAnimation);
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
      animationBehavior: AnimationBehavior.preserve,
    )..addListener(_tickShake);
    _grip = AnimationController(
      vsync: this,
      duration: ShakeTrack.load,
      reverseDuration: RitualMotion.settleTime,
      animationBehavior: AnimationBehavior.preserve,
    );
    _stageMotion = Listenable.merge([_flight, _shake, _grip]);
    _readingSession.addListener(_saveSession);
    _styleReady = _restoreStyle();
    _attachController();
    unawaited(_restoreMute());
    unawaited(_feedback.warm());
  }

  void _attachController() {
    final controller = _controller;
    controller.setInputEnabled(false);
    controller.addListener(_syncController);
    unawaited(_restore(controller));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    for (final art in [
      _plate,
      _obverse,
      _reverse,
      _wood,
      _shell,
      _character,
      _back,
    ]) {
      unawaited(
        precacheImage(
          art,
          context,
          onError: (_, _) {
            debugPrint('Tabletop artwork unavailable: ${art.assetName}');
          },
        ),
      );
    }
  }

  @override
  void didUpdateWidget(covariant TabletopPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller == _controller) return;
    oldWidget.controller.removeListener(_syncController);
    oldWidget.controller.setInputEnabled(false);
    suspendFeedback();
    _lastRound = null;
    _question = null;
    _draftQuestion = '';
    _releasedEarly = false;
    _lastSnapshot = null;
    _timeError = null;
    _restored = false;
    _wasHolding = false;
    _wasAutomatic = false;
    _resetReading();
    _attachController();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _queueReading();
    } else {
      _clearPointer();
      _readingHandoff?.cancel();
      _readingHandoff = null;
    }
  }

  void _syncController() {
    final controller = _controller;
    final holding = controller.holding;
    final automatic = controller.automatic;
    if (controller.pending == null && _activeRound != null) {
      _flight.stop();
      _activeRound = null;
    }
    final last = controller.lines.lastOrNull;
    if (last == null) {
      _lastRound = null;
    } else if (_lastRound?.id != last.id) {
      // Restore the visible money from the saved faces without drawing again.
      _lastRound = _CoinRound(last, CoinToss(last.coins, _random));
    }
    if (!holding) _clearPointer();
    if (controller.lines.length < CastingController.maxLines &&
        controller.pending != null &&
        _activeRound != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            controller != _controller ||
            controller.pending == null) {
          return;
        }
        _revealActiveSlot();
      });
    }
    if (controller.pending == null &&
        ((_wasHolding && !holding) || (_wasAutomatic && !automatic))) {
      _clearPreparation();
      if (_lastLanding?.isActive != true) _feedback.halt();
    }
    _wasHolding = holding;
    _wasAutomatic = automatic;
    _saveSession();
    setState(() {});
    if (_restored) _queueReading();
  }

  void _revealActiveSlot() {
    final row = _currentRow.currentContext;
    if (row == null || Scrollable.maybeOf(row) == null) return;
    Scrollable.ensureVisible(
      row,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 180),
    );
  }

  Future<void> _restore(CastingController controller) async {
    try {
      final raw = await localStorage.invokeMethod<String>('loadSession');
      if (!mounted || _controller != controller || raw == null) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final records = data['lines'] as List;
      final question = (data['question'] as String? ?? '').trim();
      final timestamp = data['timestamp'] is String
          ? data['timestamp'] as String
          : '';
      final pendingRecord = data['pending'] as Map<String, dynamic>?;
      final castCount = records.length + (pendingRecord == null ? 0 : 1);
      if (castCount > CastingController.maxLines) {
        throw const FormatException();
      }
      final lines = [
        for (var i = 0; i < records.length; i++)
          _restoreResult(i + 1, records[i] as Map<String, dynamic>),
      ];
      final pending = pendingRecord == null
          ? null
          : _restoreResult(castCount, pendingRecord);
      _lastSnapshot = raw;
      _question = question.isEmpty ? null : question;
      if (castCount != 0) {
        // Keep the actual throws even when a legacy timestamp is unusable.
        // Until explicitly corrected no derived reading is loaded or saved.
        _timeError = _calendarProblem(timestamp);
        controller.restore(timestamp, lines, pending: pending);
        if (_timeError == null &&
            lines.length == CastingController.maxLines &&
            data['reading'] != null) {
          await _readingSession.restoreReading(data['reading'], _chart());
        }
      }
    } on MissingPluginException {
      // Desktop widget tests have no Android storage channel.
    } catch (_) {
      if (mounted) _storageError('无法恢复上次卦案');
    } finally {
      if (mounted && _controller == controller) {
        _restoredComplete =
            controller.lines.length + (controller.pending == null ? 0 : 1) ==
            CastingController.maxLines;
        setState(() => _restored = true);
        _syncInput();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _controller != controller) return;
          if (_timeError != null) {
            unawaited(_repairTime());
          } else if (controller.pending != null) {
            startCast();
          } else if (_restoredComplete) {
            _readingEntered = true;
            unawaited(_enterQuestion(launch: true));
          } else if (_question == null || controller.lines.isEmpty) {
            unawaited(_enterQuestion(launch: controller.lines.isEmpty));
          } else if (!_restoredComplete && controller.lines.isNotEmpty) {
            _revealActiveSlot();
          }
        });
      }
    }
  }

  Future<void> _repairTime() async {
    final problem = _timeError;
    if (problem == null || _questionDialogOpen || _resetDialogOpen) return;
    final controller = _controller;
    _questionDialogOpen = true;
    _syncInput();
    try {
      final stamp = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _RepairTimeDialog(
          original: controller.startedAt ?? '',
          problem: problem,
        ),
      );
      if (!mounted || controller != _controller || stamp == null) return;
      controller.startedAt = stamp;
      _resetReading();
      _restoredComplete =
          controller.lines.length + (controller.pending == null ? 0 : 1) ==
          CastingController.maxLines;
      setState(() => _timeError = null);
      _saveSession();
    } finally {
      _questionDialogOpen = false;
      if (mounted && controller == _controller) _syncInput();
    }
    if (controller.pending != null) {
      startCast();
    } else if (_restoredComplete && _foreground) {
      await _openReading(0);
    } else if (_question == null && !_restoredComplete) {
      await _enterQuestion();
    }
  }

  CastResult _restoreResult(int id, Map<String, dynamic> record) {
    final coins = record['coins'] as List;
    if (coins.length != 3) throw const FormatException();
    return CastResult(
      id: id,
      coins: List<bool>.from(coins),
      automatic: record['automatic'] == true,
    );
  }

  Map<String, Object> _encodeResult(CastResult record) => {
    'coins': record.coins,
    'automatic': record.automatic,
  };

  void _syncInput() => _controller.setInputEnabled(
    _ready &&
        _restored &&
        _timeError == null &&
        _question != null &&
        !_resetDialogOpen &&
        !_deskToolOpen &&
        !_questionDialogOpen,
  );

  bool get _canEdit =>
      _controller.lines.isEmpty &&
      _controller.pending == null &&
      !_controller.holding &&
      !_controller.automatic;

  Future<void> _enterQuestion({bool launch = false}) async {
    final previous = launch && _restoredComplete;
    if (!_restored ||
        _timeError != null ||
        _questionDialogOpen ||
        _resetDialogOpen ||
        (!previous && _question != null && !_canEdit)) {
      return;
    }
    final controller = _controller;
    _questionDialogOpen = true;
    _syncInput();
    final editing = _question != null && !launch;
    final showTools = previous || (!editing && _canEdit);
    var autoStart = false;
    if (showTools) setState(() => _asking = true);
    try {
      final question = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        barrierColor: const Color(0xb00e0b08),
        requestFocus: true,
        builder: (context) => _DeskDialog(
          ask: true,
          toolbar: showTools ? _header(14, 50, true) : null,
          onAuto: showTools ? () => autoStart = true : null,
          allowManual: showTools,
          previous: previous,
          initialText: previous ? '' : _question ?? _draftQuestion,
          editing: editing,
          onChanged: (value) {
            if (!editing && mounted && controller == _controller) {
              _draftQuestion = value;
            }
          },
        ),
      );
      if (!mounted || _controller != controller) return;
      if (question == null) {
        if (previous) unawaited(_openReading(0));
        return;
      }
      _draftQuestion = '';
      setState(() => _question = question);
      if (previous) {
        suspendFeedback();
        _releasedEarly = false;
        _resetReading();
        controller.reset();
      }
      _saveSession();
    } finally {
      _questionDialogOpen = false;
      if (mounted && showTools) setState(() => _asking = false);
      if (mounted && _controller == controller) {
        _syncInput();
        if (autoStart && _foreground && _question != null) {
          controller.finishAutomatically();
        }
      }
    }
  }

  Future<void> _viewQuestion() async {
    final question = _question;
    if (question == null || _questionDialogOpen || _resetDialogOpen) return;
    if (_canEdit) return _enterQuestion();
    _questionDialogOpen = true;
    _syncInput();
    _readingHandoff?.cancel();
    _readingHandoff = null;
    try {
      await showDialog<void>(
        context: context,
        barrierColor: const Color(0xa80e0b08),
        builder: (_) => _DeskDialog(ask: false, originalQuestion: question),
      );
    } finally {
      _questionDialogOpen = false;
      if (mounted) {
        _syncInput();
        _queueReading();
      }
    }
  }

  Future<void> _inspectScore(int? position) async {
    if (_questionDialogOpen ||
        _resetDialogOpen ||
        _controller.automatic ||
        _controller.holding ||
        _controller.pending != null) {
      return;
    }
    final lines = _controller.lines;
    final stamp = _timeError == null ? _controller.startedAt : null;
    _questionDialogOpen = true;
    _syncInput();
    _readingHandoff?.cancel();
    _readingHandoff = null;
    try {
      await showDialog<void>(
        context: context,
        barrierColor: const Color(0xab0b100d),
        builder: (_) =>
            _ScoreDialog(position: position, lines: lines, timestamp: stamp),
      );
    } finally {
      _questionDialogOpen = false;
      if (mounted) {
        _syncInput();
        _queueReading();
      }
    }
  }

  Future<void> _confirmReset() async {
    if (_resetDialogOpen || _questionDialogOpen) return;
    final controller = _controller;
    _resetDialogOpen = true;
    _readingHandoff?.cancel();
    _readingHandoff = null;
    _syncInput();
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0xa80e0b08),
      builder: (_) => const _DeskDialog(ask: false),
    );
    _resetDialogOpen = false;
    if (!mounted || _controller != controller) return;
    if (confirmed == true) {
      _reset();
    } else {
      _syncInput();
      _queueReading();
    }
  }

  Widget _header(double inset, double height, bool enabled) =>
      ValueListenableBuilder<bool?>(
        valueListenable: _sound,
        builder: (context, muted, _) => _DeskHeader(
          inset: inset,
          height: height,
          muted: muted ?? false,
          onMute: muted == null ? null : _toggleMute,
          onScene: enabled ? () => _openDeskTool(_changeStyle) : null,
          onModel: enabled && _restored
              ? () => _openDeskTool(() => openModelSettings(context))
              : null,
        ),
      );

  Future<void> _restoreStyle() async {
    try {
      final restored = await _DeskStyle.load();
      if (mounted) setState(() => _style = restored);
    } on MissingPluginException {
      // A development host can still preview the two bundled backgrounds.
    } catch (_) {
      if (mounted) _storageError('上次的案景打不开，已显示原来的木桌。');
    }
  }

  Future<void> _openDeskTool(Future<void> Function() open) async {
    if (_deskToolOpen ||
        _controller.holding ||
        _controller.pending != null ||
        _controller.automatic) {
      return;
    }
    _deskToolOpen = true;
    _clearPointer();
    _syncInput();
    _readingHandoff?.cancel();
    _readingHandoff = null;
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      await open();
    } finally {
      _deskToolOpen = false;
      if (mounted) {
        _syncInput();
        _queueReading();
      }
    }
  }

  Future<void> _changeStyle() async {
    await _styleReady;
    if (!mounted) return;
    final result = await showModalBottomSheet<_DeskStyle>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      enableDrag: false,
      isDismissible: false,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0xab090907),
      builder: (_) => _BackgroundSheet(initial: _style, aspect: _sceneAspect),
    );
    if (mounted && result != null) {
      setState(() => _style = result);
    }
  }

  double _sceneAspect = 4 / 3;

  Future<void> _restoreMute() async {
    try {
      final muted = await localStorage.invokeMethod<bool>('loadMuted');
      if (mounted && muted != null) _feedback.muted = muted;
    } on MissingPluginException {
      // The current setting can still be changed without persistence.
    } catch (_) {
      if (mounted) _storageError('无法读取音效设置');
    } finally {
      if (mounted) _sound.value = _feedback.muted;
    }
  }

  Future<void> _toggleMute() async {
    final muted = !_feedback.muted;
    _feedback.muted = muted;
    _sound.value = muted;
    try {
      await localStorage.invokeMethod<void>('saveMuted', muted);
    } on MissingPluginException {
      // The current setting still applies until the app closes.
    } catch (_) {
      if (mounted) _storageError('暂无法保存音效设置');
    }
  }

  void _storageError(String message) {
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(message)));
  }

  void _saveSession() {
    if (!_restored || _timeError != null) return;
    final records = _controller.lines;
    final pending = _controller.pending;
    final encoded = records.isEmpty && pending == null && _question == null
        ? null
        : jsonEncode({
            'question': _question ?? '',
            'timestamp': _controller.startedAt,
            'lines': records.map(_encodeResult).toList(),
            if (pending != null) 'pending': _encodeResult(pending),
            'reading': ?_readingSession.savedReading,
          });
    if (encoded == _lastSnapshot) return;
    _lastSnapshot = encoded;
    unawaited(
      localStorage.invokeMethod<void>('saveSession', encoded).catchError((
        Object error,
      ) {
        if (error is MissingPluginException || !mounted) return;
        if (_lastSnapshot == encoded) _lastSnapshot = null;
        _storageError('卦案暂无法保存');
      }),
    );
  }

  void _queueReading() {
    if (!_restored ||
        _timeError != null ||
        !_foreground ||
        _resetDialogOpen ||
        _deskToolOpen ||
        _questionDialogOpen ||
        _readingEntered ||
        _readingHandoff != null ||
        _controller.lines.length != CastingController.maxLines) {
      return;
    }
    _readingHandoff = Timer(const Duration(milliseconds: 1500), () {
      _readingHandoff = null;
      if (mounted && _foreground) {
        unawaited(_openReading(_restoredComplete ? 0 : 1));
      }
    });
  }

  Map<String, Object?> _chart() {
    final lines = _controller.lines;
    return buildChart(
      lines.map((line) => line.value).toList(),
      question: _question ?? '',
      timestamp: _controller.startedAt,
      coins: [
        for (final line in lines)
          [for (final back in line.coins) back ? '背' : '字'],
      ],
      methods: [for (final line in lines) line.automatic ? '自动' : '手动'],
    );
  }

  Future<void> _openReading(int initialTab) async {
    final controller = _controller;
    final lines = controller.lines;
    if (_readingOpen ||
        _resetDialogOpen ||
        lines.length != CastingController.maxLines) {
      return;
    }
    _readingHandoff?.cancel();
    _readingHandoff = null;
    _readingEntered = true;
    late final Map<String, Object?> chart;
    try {
      if (controller.startedAt == null) throw const FormatException();
      chart = _chart();
    } catch (_) {
      final problem = _calendarProblem(controller.startedAt ?? '');
      if (problem == null) {
        _storageError('无法排盘，请核对六爻记录。');
        return;
      }
      setState(() => _timeError = problem);
      return _repairTime();
    }
    final session = _readingSession;
    _readingOpen = true;
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReadingPage(
            chart: chart,
            request: widget.readingRequest,
            session: session,
            initialTab: initialTab,
            autoRead: !_restoredComplete,
            onQuestion: (value) {
              if (!mounted || !identical(session, _readingSession)) return;
              setState(() => _question = value);
              _saveSession();
            },
          ),
        ),
      );
    } finally {
      _readingOpen = false;
    }
  }

  void pulse(double intensity) {
    if (!_ready || _question == null || _activeRound != null) return;
    final physical = !_controller.holding && !_controller.automatic;
    if (physical && _preparation == _DeskPhase.idle) _loadCoins();
    _strength = intensity.clamp(0.0, 1.0);
    if (physical) {
      _releasedEarly = false;
      _physicalIdle?.cancel();
      _physicalIdle = Timer(const Duration(milliseconds: 390), () {
        if (!mounted || _controller.holding || _controller.automatic) return;
        setState(_clearPreparation);
        _feedback.halt();
      });
    }
  }

  void _loadCoins() {
    if (_preparation != _DeskPhase.idle) return;
    _lastLanding?.cancel();
    _strength = .56;
    _turns = _entries = 0;
    _pose = RitualPose.rest;
    setState(() => _preparation = _DeskPhase.load);
    _grip.forward(from: 0);
    _shake.repeat();
  }

  void prepareAutomaticRound() => _loadCoins();

  void _tickShake() {
    final elapsed = _shake.lastElapsedDuration;
    if (elapsed == null || _preparation == _DeskPhase.idle) return;
    // The same elapsed time selects both the visible stroke and the sound.
    // After a stalled frame skip expired transients rather than playing a burst.
    while (_entries < 3 && ShakeTrack.entryAt(_entries) <= elapsed) {
      final at = ShakeTrack.entryAt(_entries++);
      if (elapsed - at < const Duration(milliseconds: 40)) {
        _feedback.entry(index: _entries - 1);
      }
    }
    if (elapsed >= ShakeTrack.load && _preparation == _DeskPhase.load) {
      setState(() => _preparation = _DeskPhase.shake);
    }
    _pose = RitualMotion.at(elapsed);
    final turns = RitualMotion.turns(elapsed);
    if (turns <= _turns) return;
    _turns = turns;
    final at = RitualMotion.turnAt(turns - 1);
    if (elapsed - at < const Duration(milliseconds: 55)) {
      _feedback.shake(
        _strength * (.55 + .45 * _pose.travel.abs()),
        turn: turns - 1,
      );
    }
  }

  void startCast() {
    final cast = _controller.pending;
    if (!_ready || cast == null || _activeRound?.id == cast.id) return;
    _releasedEarly = false;
    final round = _CoinRound(cast, CoinToss(cast.coins, _random));
    _clearPreparation();
    setState(() {
      _activeRound = round;
      _exits = 0;
      _nextImpact = 0;
    });
    // Let the true faces remain visible before committing the line to the ledger.
    _flight.duration =
        releaseLead + round.toss.duration + const Duration(milliseconds: 220);
    _flight.forward(from: 0);
  }

  void _dispatchImpacts() {
    final toss = _activeRound?.toss;
    final elapsed = _flightElapsed;
    if (toss == null || elapsed == null) return;
    while (_exits < toss.exits.length && toss.exits[_exits] <= elapsed) {
      final at = toss.exits[_exits++];
      if (elapsed - at < const Duration(milliseconds: 50)) _feedback.pour();
    }
    while (_nextImpact < toss.impacts.length &&
        toss.impacts[_nextImpact].at <= elapsed) {
      final impact = toss.impacts[_nextImpact++];
      final coin = toss.coins[impact.coinIndex];
      final pan =
          (!_style.simple
              ? coin.tableRest.dx / tableSize.width - .5
              : coin.landing.dx - .5) *
          1.65;
      if (elapsed - impact.at < const Duration(milliseconds: 50)) {
        _feedback.contact(impact.phase, pan, coinIndex: impact.coinIndex);
      }
    }
  }

  Duration? get _flightElapsed => _activeRound == null
      ? null
      : (_flight.lastElapsedDuration ?? Duration.zero) - releaseLead;

  void _finishAnimation(AnimationStatus status) {
    final round = _activeRound;
    if (!status.isCompleted || round == null) return;
    _lastRound = round;
    _activeRound = null;
    _lastLanding?.cancel();
    _lastLanding = Timer(const Duration(milliseconds: 800), () {
      if (mounted) setState(() => _lastLanding = null);
    });
    _controller.settle(round.id);
  }

  void _clearPreparation() {
    _shake.stop();
    _grip.reverse();
    _physicalIdle?.cancel();
    _physicalIdle = null;
    _preparation = _DeskPhase.idle;
  }

  void suspendFeedback() {
    _activeRound = null;
    _lastLanding?.cancel();
    _accessibleRelease?.cancel();
    _clearPreparation();
    _clearPointer();
    _flight.stop();
    _pose = RitualPose.rest;
    _grip.value = 0;
    _feedback.halt();
  }

  void _reset() {
    suspendFeedback();
    _timeError = null;
    _question = null;
    _draftQuestion = '';
    _releasedEarly = false;
    _resetReading();
    _controller.reset();
    _syncInput();
    unawaited(_enterQuestion());
  }

  void _resetReading() {
    _readingHandoff?.cancel();
    _readingHandoff = null;
    _readingSession.dispose();
    _readingSession = ReadingSession()..addListener(_saveSession);
    _readingEntered = false;
    _restoredComplete = false;
  }

  void _clearPointer() {
    _sceneDelay?.cancel();
    _sceneDelay = null;
    _holdPointer = null;
    _holdOrigin = null;
  }

  void _beginHold(PointerDownEvent event, {bool scene = false}) {
    if (_holdPointer != null || event.buttons != 1 || _controller.holding) {
      return;
    }
    _holdPointer = event.pointer;
    _holdOrigin = event.position;
    // Cancel as soon as a scroll can win in the scene. The fixed button
    // allows a little more finger movement while pressing.
    _holdSlop = scene ? kTouchSlop : 24;
    if (scene) {
      // A quick tap or the start of a scroll must not load the shell.
      _sceneDelay = Timer(const Duration(milliseconds: 120), _startHold);
    } else {
      _startHold();
    }
  }

  void _startHold() {
    _sceneDelay = null;
    if (!mounted || !_foreground || _holdPointer == null) {
      _clearPointer();
      return;
    }
    _releasedEarly = false;
    _controller.beginHold();
    if (_controller.holding) _loadCoins();
  }

  void _moveHold(PointerMoveEvent event) {
    final origin = _holdOrigin;
    if (_holdPointer != event.pointer || origin == null) return;
    if ((event.position - origin).distance > _holdSlop) _cancelHold(event);
  }

  void _endHold(PointerUpEvent event) {
    if (_holdPointer != event.pointer) return;
    final waiting = _sceneDelay != null;
    _clearPointer();
    if (waiting) return;
    _releasedEarly =
        _controller.holding && _controller.charge < CastingController.maxCharge;
    _controller.endHold();
  }

  void _cancelHold(PointerEvent event) {
    if (_holdPointer != event.pointer) return;
    final waiting = _sceneDelay != null;
    _clearPointer();
    if (waiting) return;
    _releasedEarly = _controller.holding;
    _controller.cancelHold();
  }

  // An accessibility long-press has no separate pointer release event.
  void _accessibleHold() {
    if (_controller.holding) return;
    _controller.beginHold();
    if (!_controller.holding) return;
    _loadCoins();
    _accessibleRelease?.cancel();
    _accessibleRelease = Timer(const Duration(milliseconds: 780), () {
      if (_holdPointer == null) _controller.endHold();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_syncController);
    _clearPointer();
    _accessibleRelease?.cancel();
    _lastLanding?.cancel();
    _readingHandoff?.cancel();
    _clearPreparation();
    _readingSession.dispose();
    _flight.dispose();
    _shake.dispose();
    _grip.dispose();
    _sound.dispose();
    _feedback.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lines = _controller.lines;
    final complete = lines.length == CastingController.maxLines;
    final ready =
        _ready && _restored && _question != null && _timeError == null;
    final automatic = _controller.automatic;
    final canHold =
        ready && !complete && _controller.pending == null && !automatic;
    final canAuto = canHold && !_controller.holding;
    final fullHold =
        _controller.holding &&
        _controller.charge == CastingController.maxCharge;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: _deskBackground,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: SafeArea(
          minimum: const EdgeInsets.only(bottom: 3),
          child: LayoutBuilder(
            builder: (context, viewport) {
              final width = math.min(viewport.maxWidth, 520.0);
              final compact = width < 360 || viewport.maxHeight < 690;
              final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final extra = (textScale - 1).clamp(0.0, 1.0);
              final inset = compact ? 13.0 : 18.0;
              final headerHeight = (compact ? 48.0 : 56.0) + extra * 5;
              final ledgerHeading = (compact ? 40.0 : 48.0) + extra * 9;
              final minRowHeight = (compact ? 27.0 : 32.0) + extra * 14;
              final questionHeight = (compact ? 41.0 : 48.0) + extra * 14;
              final controlMargin = compact ? 9.0 : 14.0;
              final controlHeight = (compact ? 55.0 : 60.0) + extra * 26;
              final footerHeight = (compact ? 44.0 : 48.0) + extra * 20;
              final fixedHeight =
                  headerHeight +
                  ledgerHeading +
                  questionHeight +
                  minRowHeight * 6 +
                  2 +
                  controlMargin +
                  controlHeight +
                  footerHeight +
                  (complete ? 60 : 0);
              final available = viewport.maxHeight - fixedHeight;
              // Keep all six slots and controls together on a 320 dp phone.
              final sceneHeight = available.clamp(
                width * (compact ? .58 : .62),
                width * .84,
              );
              _sceneAspect = width / sceneHeight;
              final rowHeight =
                  minRowHeight + math.max(0.0, available - sceneHeight) / 6;
              final needsScroll =
                  sceneHeight + fixedHeight > viewport.maxHeight;
              final nextIndex = math.min(lines.length, 5);
              final body = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AnimatedBuilder(
                    animation: _stageMotion,
                    builder: (context, _) {
                      final pose = _preparation == _DeskPhase.idle
                          ? _pose.settle(1 - _grip.value)
                          : _pose;
                      final elapsed = _flightElapsed;
                      final phase = _deskPhase(elapsed);
                      final landing =
                          _activeRound ??
                          (_lastLanding?.isActive == true ? _lastRound : null);
                      return RepaintBoundary(
                        child: _DeskStage(
                          frame: (child) => Listener(
                            key: const ValueKey('hold-scene'),
                            behavior: HitTestBehavior.opaque,
                            onPointerDown: canHold
                                ? (event) => _beginHold(event, scene: true)
                                : null,
                            onPointerMove: _moveHold,
                            onPointerUp: _endHold,
                            onPointerCancel: _cancelHold,
                            child: child,
                          ),
                          height: sceneHeight,
                          questionHeight: questionHeight,
                          inset: inset,
                          question: _question,
                          editable: _canEdit,
                          onQuestion:
                              automatic ||
                                  _controller.holding ||
                                  _controller.pending != null
                              ? null
                              : _question != null
                              ? _viewQuestion
                              : (_restored && !complete
                                    ? _enterQuestion
                                    : null),
                          style: _style,
                          phase: phase,
                          pose: pose,
                          grip: _grip.value,
                          previous: _lastRound?.toss,
                          toss: landing?.toss,
                          elapsed: elapsed,
                          result: landing?.result,
                          complete: complete,
                        ),
                      );
                    },
                  ),
                  if (complete) _DeskHexagrams(lines: lines, inset: inset),
                  _DeskLedger(
                    lines: lines,
                    focusKey: _currentRow,
                    onInspect:
                        !_restored ||
                            automatic ||
                            _controller.holding ||
                            _controller.pending != null
                        ? null
                        : _inspectScore,
                    phase: _activeRound != null
                        ? _DeskPhase.pour
                        : _preparation,
                    activeIndex: nextIndex,
                    headingHeight: ledgerHeading,
                    rowHeight: rowHeight,
                    inset: inset,
                  ),
                ],
              );
              final actions = Padding(
                padding: EdgeInsets.fromLTRB(inset, controlMargin, inset, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: complete
                          ? _DeskKey(
                              height: controlHeight,
                              key: const ValueKey('open-chart'),
                              icon: Icons.grid_view_outlined,
                              title: '查看排盘',
                              caption: '看六爻明细',
                              onTap: () => _openReading(0),
                            )
                          : Listener(
                              key: const ValueKey('hold-to-cast'),
                              behavior: HitTestBehavior.opaque,
                              onPointerDown: canHold ? _beginHold : null,
                              onPointerMove: _moveHold,
                              onPointerUp: _endHold,
                              onPointerCancel: _cancelHold,
                              child: _DeskKey(
                                height: controlHeight,
                                brass: true,
                                icon: !ready
                                    ? Icons.edit_outlined
                                    : fullHold
                                    ? Icons.pan_tool_outlined
                                    : Icons.touch_app_outlined,
                                enabled: canHold || (!ready && _restored),
                                pressed: _controller.holding,
                                title: !ready
                                    ? '填写问题'
                                    : fullHold
                                    ? '松手落钱'
                                    : '长按摇卦',
                                caption: !ready
                                    ? '写下想问的事'
                                    : _controller.holding
                                    ? (fullHold ? '现在可以松手' : '继续按住')
                                    : '按住，提示后松手',
                                progress: _controller.holding
                                    ? _controller.charge /
                                          CastingController.maxCharge
                                    : null,
                                onTap: !ready && _restored
                                    ? _enterQuestion
                                    : null,
                                onHold: canHold ? _accessibleHold : null,
                              ),
                            ),
                    ),
                    SizedBox(width: compact ? 7 : 10),
                    Expanded(
                      child: complete
                          ? _DeskKey(
                              height: controlHeight,
                              key: const ValueKey('open-reading'),
                              icon: Icons.menu_book_outlined,
                              brass: true,
                              title: '查看解卦',
                              caption: '看结论和依据',
                              onTap: () => _openReading(1),
                            )
                          : _DeskKey(
                              height: controlHeight,
                              key: const ValueKey('automatic-cast'),
                              icon: automatic
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              enabled: automatic || canAuto,
                              pressed: automatic,
                              title: automatic ? '暂停' : '自动摇完',
                              caption: automatic
                                  ? '摇过的次数会保留'
                                  : '还需摇 ${6 - lines.length} 次',
                              label: automatic ? '停止自动投掷' : null,
                              onTap: automatic
                                  ? _controller.stopAutomatically
                                  : (canAuto
                                        ? _controller.finishAutomatically
                                        : null),
                            ),
                    ),
                  ],
                ),
              );
              return Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: width,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      image: DecorationImage(image: _wood, fit: BoxFit.cover),
                      color: _deskBackground,
                    ),
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xf422302b),
                            Color(0xf3182421),
                            Color(0xf816201e),
                          ],
                          stops: [0, .44, 1],
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_asking)
                            SizedBox(height: headerHeight)
                          else
                            _header(
                              inset,
                              headerHeight,
                              !automatic &&
                                  !_controller.holding &&
                                  _controller.pending == null,
                            ),
                          Expanded(
                            child: needsScroll
                                ? SingleChildScrollView(child: body)
                                : body,
                          ),
                          if (_timeError == null)
                            actions
                          else
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                inset,
                                controlMargin,
                                inset,
                                0,
                              ),
                              child: _DeskKey(
                                key: const ValueKey('repair-cast-time'),
                                height: controlHeight,
                                brass: true,
                                icon: Icons.edit_calendar_outlined,
                                title: '修正起卦时间',
                                caption: '已保留原来的投掷记录',
                                onTap: _repairTime,
                              ),
                            ),
                          _DeskFooter(
                            inset: inset,
                            pending: _controller.pending != null,
                            height: footerHeight,
                            lines: lines,
                            complete: complete,
                            ready: ready,
                            automatic: automatic,
                            holding: _controller.holding,
                            charge: _controller.charge,
                            releasedEarly: _releasedEarly,
                            timeInvalid: _timeError != null,
                            onReset:
                                _restored &&
                                    (ready ||
                                        lines.isNotEmpty ||
                                        _timeError != null)
                                ? _confirmReset
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  _DeskPhase _deskPhase(Duration? elapsed) {
    if (elapsed != null) {
      return elapsed < const Duration(milliseconds: 350)
          ? _DeskPhase.pour
          : _DeskPhase.land;
    }
    if (_lastLanding?.isActive == true) return _DeskPhase.land;
    return _preparation;
  }
}

class _CoinRound {
  const _CoinRound(this.result, this.toss);

  final CastResult result;
  final CoinToss toss;
  int get id => result.id;
}
