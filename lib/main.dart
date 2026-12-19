import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'casting.dart';
import 'tabletop.dart';

void main() {
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(
      ['六爻 · 钱面实拍'],
      '《乾隆通寶》，國立故宮博物院，臺北，CC BY 4.0 @ www.npm.gov.tw。\n'
      'https://digitalarchive.npm.gov.tw/Collection/Detail/9082?dep=U\n'
      'https://creativecommons.org/licenses/by/4.0/\n'
      '字面、背面取自同一枚馆藏钱币，已裁切去背、缩放并调整明暗。',
    );
  });
  runApp(const LiuYaoApp());
}

class LiuYaoApp extends StatefulWidget {
  const LiuYaoApp({super.key});

  @override
  State<LiuYaoApp> createState() => _LiuYaoAppState();
}

class _LiuYaoAppState extends State<LiuYaoApp> {
  final _tabletop = GlobalKey<TabletopPageState>();
  late final CastingController _casting;
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<UserAccelerometerEvent>? _accelerometer;

  @override
  void initState() {
    super.initState();
    _casting = CastingController(
      onPulse: (intensity) => _tabletop.currentState?.pulse(intensity),
      onCast: () => _tabletop.currentState?.startCast(),
      onAutomaticRound: () => _tabletop.currentState?.prepareAutomaticRound(),
      inputEnabled: false,
    );
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycleChanged);
    _onLifecycleChanged(
      WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.detached,
    );
  }

  void _onLifecycleChanged(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _casting.resume();
      _accelerometer ??=
          userAccelerometerEventStream(
            samplingPeriod: SensorInterval.gameInterval,
          ).listen(
            (event) => _casting.sample(event.x, event.y, event.z),
            onError: (Object error, StackTrace stackTrace) {
              // The tabletop still accepts press and release without a sensor.
            },
          );
      return;
    }

    _stopAccelerometer();
    _casting.suspend();
    _tabletop.currentState?.suspendFeedback();
  }

  void _stopAccelerometer() {
    unawaited(_accelerometer?.cancel());
    _accelerometer = null;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _stopAccelerometer();
    _casting.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '六爻',
      debugShowCheckedModeBanner: false,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFB08751),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF1A1612),
        fontFamily: 'serif',
        appBarTheme: const AppBarThemeData(
          systemOverlayStyle: SystemUiOverlayStyle.light,
        ),
      ),
      home: TabletopPage(key: _tabletop, controller: _casting),
    );
  }
}
