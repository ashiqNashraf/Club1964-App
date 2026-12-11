// Club 1964: the band page's battery chart and waiting count, and the low
// heart-rate alert (the high alert's policy fed a mirrored reading).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:openstrap_edge/l10n/app_localizations.dart';
import 'package:openstrap_edge/l10n/display_text.dart';
import 'package:openstrap_edge/notify/hr_threshold_alert.dart';
import 'package:openstrap_edge/state/app_state.dart';
import 'package:openstrap_edge/ui2/profile/devices.dart'
    show bandWaitingSeconds, hourlyBatterySeries;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('battery history buckets by hour and leaves unreported hours empty', () {
    final now = DateTime.fromMillisecondsSinceEpoch(100 * 3600 * 1000);
    final end = now.millisecondsSinceEpoch ~/ 1000;
    final rows = [
      {'ts': end - 3600 + 10, 'battery_pct': 80}, // last hour
      {'ts': end - 3600 + 20, 'battery_pct': 70}, // same hour: averaged
      {'ts': end - 3 * 3600 + 5, 'battery_pct': 90},
      {'ts': end - 200 * 3600, 'battery_pct': 10}, // older than the window
      {'ts': end - 2 * 3600, 'battery_pct': null},
    ];
    final s = hourlyBatterySeries(rows, now, hours: 4);
    expect(s, [null, 90.0, null, 75.0]);
  });

  test('waiting time is the band newest second less the newest here', () {
    final here = DateTime.fromMillisecondsSinceEpoch(1000 * 1000);
    expect(bandWaitingSeconds(1000 + 5400, here), 5400);
    expect(bandWaitingSeconds(900, here), 0);
    expect(bandWaitingSeconds(null, here), isNull);
    expect(bandWaitingSeconds(2000, null), isNull);
  });

  test('a mirrored reading makes the policy fire at or below the low limit',
      () {
    const mirror = 300, limit = 50;
    final a = HrThresholdAlert(hold: const Duration(minutes: 10))
      ..stillOnly = false
      ..target = mirror - limit;
    final t0 = DateTime(2026, 12, 11, 3);
    List<int> run(int Function(int) hr, int to) {
      final asks = <int>[];
      for (var s = 0; s <= to; s++) {
        final at = t0.add(Duration(seconds: s));
        if (a.onSample(at, mirror - hr(s))) {
          asks.add(s);
          a.confirmFired(at);
        }
      }
      return asks;
    }

    // 55 bpm is above the limit: nothing.
    expect(run((_) => 55, 1200), isEmpty);
    a.reset();
    a.target = mirror - limit;
    // 46 bpm held: one alert once 10 minutes have passed.
    expect(run((_) => 46, 1200), [600]);
  });

  test('the low alert body is translated in every shipped locale', () {
    final body = AppState.lowHrAlertBody(45);
    for (final code in ['de', 'es', 'fr', 'hi', 'ru', 'th', 'zh']) {
      final out =
          localizedNotificationText(lookupAppLocalizations(Locale(code)), body);
      expect(out, isNot(body), reason: code);
      expect(out, contains('45'), reason: code);
    }
  });
}
