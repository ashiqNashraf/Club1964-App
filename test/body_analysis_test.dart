import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openstrap_edge/health/health_store_view.dart';
import 'package:openstrap_edge/ui2/screens/store_cards.dart' show BodyCard;
import 'package:openstrap_edge/health/health_measurement_import.dart';
import 'package:openstrap_edge/ui2/screens/body_screen.dart';

import 'support/pair_ui_support.dart' show pumpPair;

const _day = 86400;

void main() {
  group('BodyTrendCard.change30', () {
    test('newest minus the newest reading at least 30 days older', () {
      final r = [
        (value: 80.0, source: 'Scale', ts: 100 * _day),
        (value: 81.0, source: 'Scale', ts: 80 * _day),
        (value: 82.0, source: 'Scale', ts: 69 * _day),
        (value: 90.0, source: 'Scale', ts: 10 * _day),
      ];
      expect(BodyTrendCard.change30(r), -2.0);
    });

    test('null without a reading 30 days back', () {
      expect(BodyTrendCard.change30(const []), isNull);
      expect(
          BodyTrendCard.change30([
            (value: 80.0, source: 'Scale', ts: 100 * _day),
            (value: 81.0, source: 'Scale', ts: 90 * _day),
          ]),
          isNull);
    });
  });

  group('BodyTrendCard.daily', () {
    test('one value per day, gaps stay null, starts at the first reading', () {
      final base = DateTime(2026, 12, 10, 8).millisecondsSinceEpoch ~/ 1000;
      final r = [
        (value: 80.0, source: 'S', ts: base),
        (value: 80.5, source: 'S', ts: base - 3 * _day),
      ];
      final d = BodyTrendCard.daily(r);
      expect(d, [80.5, null, null, 80.0]);
    });

    test('the newest reading of a day wins', () {
      final base = DateTime(2026, 12, 10, 20).millisecondsSinceEpoch ~/ 1000;
      final r = [
        (value: 79.0, source: 'S', ts: base),
        (value: 81.0, source: 'S', ts: base - 3600),
        (value: 82.0, source: 'S', ts: base - _day),
      ];
      expect(BodyTrendCard.daily(r), [82.0, 79.0]);
    });
  });

  group('BodyData.vo2max', () {
    test('the newer of the run estimate and the watch reading', () {
      const watch = (value: 44.0, source: 'Apple Watch', ts: 200);
      expect(
          const BodyData(
            series: {
              kKindVo2max: [watch]
            },
            runVo2max: (value: 47.0, ts: 100),
          ).vo2max,
          (value: 44.0, ts: 200, source: 'Apple Watch'));
      expect(
          const BodyData(
            series: {
              kKindVo2max: [watch]
            },
            runVo2max: (value: 47.0, ts: 300),
          ).vo2max,
          (value: 47.0, ts: 300, source: null));
    });

    test('null with neither', () {
      expect(const BodyData().vo2max, isNull);
    });
  });

  test('vo2maxRowsFrom keeps plausible, named, foreign samples', () {
    final rows = vo2maxRowsFrom([
      {'uuid': 'a', 'ts': 10, 'value': 45.5, 'source': 'Apple Watch'},
      {'uuid': 'b', 'ts': 11, 'value': 3.0, 'source': 'Apple Watch'},
      {'uuid': '', 'ts': 12, 'value': 45.0, 'source': 'Apple Watch'},
      {'uuid': 'c', 'ts': 13, 'value': 40.0, 'source': 'com.club1964.app'},
      {'uuid': 'd', 'ts': 14, 'value': 41.0, 'source': ' '},
      'junk',
    ], ownId: 'com.club1964.app');
    expect(rows.map((r) => r['uuid']), ['a', 'd']);
    expect(rows.first['kind'], kKindVo2max);
    expect(rows.last['source'], 'Unknown app');
  });

  testWidgets('the Body card stays as a way in without scale readings',
      (t) async {
    await pumpPair(t, const Scaffold(body: BodyCard(data: StoreSnapshot())));
    expect(find.byKey(const ValueKey('health-body-empty')), findsOneWidget);
    expect(find.text('Body analysis'), findsOneWidget);
    expect(find.byKey(const ValueKey('health-body')), findsNothing);
  });

  testWidgets('with a reading it shows the reading', (t) async {
    await pumpPair(
        t,
        const Scaffold(
            body: BodyCard(
                data: StoreSnapshot(latest: {
          kKindWeight: (value: 80.0, source: 'Withings', ts: 1786000000)
        }))));
    expect(find.byKey(const ValueKey('health-body')), findsOneWidget);
    expect(find.byKey(const ValueKey('health-body-empty')), findsNothing);
  });
}
