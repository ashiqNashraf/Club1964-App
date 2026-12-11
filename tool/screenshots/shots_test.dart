// Renders the README screenshots of the Gold Night design.
//
// Not part of the test suite (it lives outside test/). Run it with
//   flutter test tool/screenshots/shots_test.dart --update-goldens
// and the PNGs land in screenshots/. The club1964-screenshots workflow does
// this on CI and commits the result.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:openstrap_edge/health/health_measurement_import.dart'
    show kKindBodyFat, kKindVo2max, kKindWeight;
import 'package:openstrap_edge/health/health_store_view.dart'
    show StoreSnapshot;
import 'package:openstrap_edge/l10n/app_localizations.dart';
import 'package:openstrap_edge/models/metric.dart';
import 'package:openstrap_edge/state/app_state.dart';
import 'package:openstrap_edge/sync/paired_device.dart';
import 'package:openstrap_edge/ui2/activity/day_strain.dart';
import 'package:openstrap_edge/ui2/onboarding/pairing.dart'
    show PairPhase, PairingView;
import 'package:openstrap_edge/ui2/profile/devices.dart'
    show DeviceDetailView, HealthSource, SourceTier;
import 'package:openstrap_edge/ui2/screens/body_screen.dart'
    show BodyData, BodyTrendCard, FitnessAgeCard;
import 'package:openstrap_edge/ui2/screens/store_cards.dart' show BodyCard;
import 'package:openstrap_edge/ui2/screens/screens.dart';
import 'package:openstrap_edge/ui2/ui2.dart';
import '../../test/support/lexend.dart';

Future<void> _loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(entry['family'] as String);
    for (final font in (entry['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
  final manrope = Directory('assets/fonts/Manrope')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.ttf'));
  await loadLexendForTest(); for (final family in const ['Manrope', '.SF Pro Text', 'Roboto']) {
    final loader = FontLoader(family);
    for (final f in manrope) {
      loader.addFont(
          f.readAsBytes().then((b) => ByteData.sublistView(Uint8List.fromList(b))));
    }
    await loader.load();
  }
}

Metric _m(num v) => Metric(value: v, confidence: .9, tier: MetricTier.high);

DateTime get _today {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

String _id(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

int _ts(DateTime d) => d.millisecondsSinceEpoch ~/ 1000;

List<ChartPoint> _daily(List<double> v) => [
      for (var i = 0; i < v.length; i++)
        (
          t: _ts(_today
              .subtract(Duration(days: v.length - 1 - i))
              .add(const Duration(hours: 12))),
          v: v[i],
        ),
    ];

Map<String, Widget Function()> _screens() {
  final onset = _today.subtract(const Duration(minutes: 70));
  final wake = _today.add(const Duration(hours: 6, minutes: 52));
  final o = _ts(onset);
  // Club 1964: a scale every other day for 90 days, and an Apple Watch VO2max.
  final now = _ts(_today.add(const Duration(hours: 7)));
  final body = BodyData(
    series: {
      kKindWeight: [
        for (var i = 0; i < 45; i++)
          (value: 76.8 - i * .04 + (i % 3) * .2, source: 'Withings', ts: now - i * 2 * 86400),
      ],
      kKindBodyFat: [
        for (var i = 0; i < 45; i++)
          (value: 18.2 + i * .03 - (i % 4) * .1, source: 'Withings', ts: now - i * 2 * 86400),
      ],
      kKindVo2max: [
        for (var i = 0; i < 12; i++)
          (value: 47.1 - i * .15, source: 'Apple Watch', ts: now - i * 7 * 86400),
      ],
    },
  );
  // Club 1964: a week of band battery, one point an hour: a steady drain,
  // two charges, and an evening with no report.
  final battery = <double?>[];
  var pct = 64.0;
  for (var h = 0; h < 168; h++) {
    if (h == 52 || h == 53 || h == 124 || h == 125) {
      pct = (pct + 38).clamp(0, 100).toDouble();
    } else {
      pct = (pct - .55).clamp(0, 100).toDouble();
    }
    battery.add(h >= 90 && h < 96 ? null : pct);
  }
  return {
    'band-detail': () => DeviceDetailView(
          HealthSource(
            name: 'WHOOP 4.0',
            kind: 'WHOOP',
            tier: SourceTier.wristOptical,
            icon: Icons.watch,
            isBand: true,
            connected: true,
            batteryPct: battery.last,
            bandFirmware: '41.17.6.0',
            lastData: DateTime.now().subtract(const Duration(minutes: 3)),
          ),
          batteryHistory: battery,
          waitingSec: 2 * 3600 + 15 * 60,
          onFind: () {},
        ),
    'body-analysis': () => SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(S.x4),
            children: [
              const NavBar('Body analysis'),
              const SizedBox(height: S.x3),
              FitnessAgeCard(data: body, sex: 'm', ageYears: 31),
              for (final k in [kKindWeight, kKindBodyFat, kKindVo2max]) ...[
                const SizedBox(height: S.x3),
                BodyTrendCard(k, body.series[k]!),
              ],
            ],
          ),
        ),
    'body-entry': () => SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(S.x4),
            children: const [BodyCard(data: StoreSnapshot())],
          ),
        ),
    'pairing': () => PairingView(
        phase: PairPhase.idle, onPair: () {}, onSkip: () {}),
    'pairing-not-in-list': () => PairingView(
        phase: PairPhase.cancelled, onPair: () {}, onSkip: () {}),
    'today': () => HomeScreen(
          data: HomeData(
            // A generic name: these images are public.
            name: 'Alex',
            dayId: _id(_today),
            recoveryState: 'final',
            readiness: _m(78),
            sleepMin: _m(452),
            sleepNeedMin: _m(470),
            sleepStages:
                const SleepStageMin(deep: 92, rem: 108, light: 228, awake: 24),
            strain: _m(11.4),
            strainTarget: const {'value': 12, 'low': 10, 'high': 14},
            rhr: _m(54),
            hrv: _m(71),
            steps: _m(8420),
            calories: _m(640),
            caloriesTotal: _m(2310),
            resp: _m(15.2),
            spo2: _m(97),
          ),
        ),
    'today-reconnect': () => HomeScreen(
          data: HomeData(
            name: 'Alex',
            dayId: _id(_today),
            recoveryState: 'final',
            readiness: _m(78),
            sleepMin: _m(452),
            sleepNeedMin: _m(470),
            strain: _m(11.4),
            rhr: _m(54),
            hrv: _m(71),
          ),
        ),
    'health': () => HealthScreen(
          data: HealthData(
            today: const {
              'daily': {
                'resting_hr': {
                  'value': 54, 'unit': 'bpm', 'confidence': .9, 'tier': 'high'
                },
              },
              'hrv': {'rmssd': 71, 'confidence': .9, 'tier': 'high'},
              'sleep': {
                'duration_min': {'value': 452, 'confidence': .9, 'tier': 'high'},
              },
              'stress': {
                'value': 28, 'confidence': .8, 'tier': 'high',
                'score': 28, 'level': 'low',
              },
              'resp': {
                'value': 15.2, 'unit': 'rpm', 'confidence': .9, 'tier': 'high'
              },
            },
            daysWithData: 30,
            charts: {
              'hrv': _daily([
                for (var i = 0; i < 30; i++) 62.0 + (i % 7) * 2.5 - (i % 3) * 1.5
              ]),
              'resting_hr':
                  _daily([for (var i = 0; i < 30; i++) 53.0 + (i % 5) * .8]),
              'sleep': _daily([
                for (var i = 0; i < 30; i++) 420.0 + (i % 6) * 9 - (i % 4) * 6
              ]),
              'stress': _daily([for (var i = 0; i < 30; i++) 25.0 + (i % 5) * 4]),
              'resp_rate':
                  _daily([for (var i = 0; i < 30; i++) 15.0 + (i % 3) * .2]),
            },
          ),
        ),
    'sleep': () => SleepDetail(
          data: SleepData(
            day: _id(_today),
            night: {
              'duration_min': 452,
              'in_bed_min': 482,
              'efficiency': .94,
              'onset_ts': o,
              'wake_ts': _ts(wake),
              'hypnogram': [
                {'t': o, 'stage': 'light'},
                {'t': o + 1500, 'stage': 'deep'},
                {'t': o + 4200, 'stage': 'light'},
                {'t': o + 6600, 'stage': 'rem'},
                {'t': o + 8400, 'stage': 'light'},
                {'t': o + 10800, 'stage': 'deep'},
                {'t': o + 12600, 'stage': 'awake'},
                {'t': o + 13200, 'stage': 'light'},
                {'t': o + 16800, 'stage': 'rem'},
                {'t': o + 19800, 'stage': 'light'},
                {'t': o + 23400, 'stage': 'rem'},
                {'t': _ts(wake), 'stage': 'awake'},
              ],
            },
            timeline: {
              'hr': [
                for (var i = 0; i <= 28; i++)
                  {'t': o + i * 960, 'v': 58 - (i < 14 ? i * .6 : (28 - i) * .4)},
              ],
              'resp': [
                {'t': o + 14400, 'v': 15.2},
              ],
            },
          ),
        ),
    'heart-rate': () => MetricDetail(
          'resting_hr',
          data: MetricData(
            daysAvailable: 30,
            series: _daily([
              for (var i = 0; i < 30; i++) 52.0 + (i % 6) * .9 - (i % 4) * .5
            ]),
          ),
        ),
    'strain': () => DayStrainDetail(
          data: DayStrainData(
            day: _today,
            curve: [
              for (var m = 0; m < 1440; m++)
                m > 400 && m < 1200 ? ((m - 400) / 70).clamp(0.0, 11.4).toDouble() : null,
            ],
            strain: 11.4,
            zoneMin: const [184, 72, 31, 12, 3],
            maxHrUsed: 188,
            peakHr: 164,
            wornMin: 1290,
            coveragePct: 96,
          ),
        ),
  };
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  for (final e in _screens().entries) {
    testWidgets('screenshot ${e.key}', (t) async {
      // The pairing and body screens scroll; show them whole.
      final tall = e.key.startsWith('pairing') || e.key == 'body-analysis';
      final height = e.key == 'band-detail' ? 1700 : (tall ? 1400 : 844);
      t.view.physicalSize = Size(390 * 3, height * 3.0);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      // ignore: invalid_use_of_visible_for_testing_member
      final app = AppState.forTesting();
      addTearDown(app.dispose);
      if (e.key == 'today-reconnect') {
        // Club 1964: a paired band that has dropped: the card offers a tap.
        app.paired = PairedDevice('shot', null, generation: 'gen4');
        app.device
          ..generation = 'gen4'
          ..connection = 'disconnected'
          ..batteryPct = 64
          ..charging = false;
      }
      if (e.key == 'today') {
        // A connected band, so the band card shows what a user sees.
        app.paired = PairedDevice('shot', null, generation: 'gen4');
        app.device
          ..generation = 'gen4'
          ..connection = 'connected'
          ..wristOn = true
          ..batteryPct = 78
          ..charging = false;
      }
      const key = ValueKey('shot');
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: ChangeNotifierProvider<AppState>.value(
          value: app,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: buildTheme(Brightness.dark),
            darkTheme: buildTheme(Brightness.dark),
            themeMode: ThemeMode.dark,
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(c).copyWith(
                padding: const EdgeInsets.only(top: 47, bottom: 34),
                viewPadding: const EdgeInsets.only(top: 47, bottom: 34),
              ),
              child: child!,
            ),
            home: Scaffold(body: e.value()),
          ),
        ),
      ));
      await t.pumpAndSettle();
      await expectLater(
        find.byKey(key),
        matchesGoldenFile('../../screenshots/${e.key}.png'),
      );
    });
  }
}
