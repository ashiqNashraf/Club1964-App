// The Today band card: battery colours, sync progress and time left, and the
// card itself drawing from a snapshot without an AppState above it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openstrap_edge/ui2/screens/band_status_card.dart';
import 'package:openstrap_edge/ui2/screens/today_cards.dart';
import 'package:openstrap_edge/ui2/ui2.dart';

void main() {
  test('battery colour follows the level, blue on the charger', () {
    expect(batteryHue(80, false), C.green);
    expect(batteryHue(50, false), C.gold);
    expect(batteryHue(20, false), C.gold);
    expect(batteryHue(19, false), C.red);
    expect(batteryHue(5, true), C.blue);
  });

  test('sync fraction is the share of the banked window on the phone', () {
    final at = DateTime.fromMillisecondsSinceEpoch(1500 * 1000);
    expect(syncFraction(1000, 2000, at), closeTo(.5, 1e-9));
    expect(syncFraction(null, 2000, at), isNull);
    expect(syncFraction(2000, 2000, at), isNull);
    expect(syncFraction(1000, 2000,
        DateTime.fromMillisecondsSinceEpoch(9000 * 1000)), 1.0);
  });

  test('time left waits for movement, then extrapolates the rate', () {
    final t0 = DateTime(2026, 12, 9, 8);
    expect(syncEta(.1, t0, .11, t0.add(const Duration(minutes: 1))), isNull);
    // 20 % in 2 minutes → 60 % to go takes 6 minutes.
    expect(syncEta(.2, t0, .4, t0.add(const Duration(minutes: 2))),
        const Duration(minutes: 6));
  });

  test('vital status: usual within 1, watch to 2, out beyond', () {
    expect(vitalStatusOf(null), VitalStatus.learning);
    expect(vitalStatusOf(.5), VitalStatus.usual);
    expect(vitalStatusOf(-1.5), VitalStatus.watch);
    expect(vitalStatusOf(2.5), VitalStatus.out);
  });

  testWidgets('the card draws a snapshot: model, status and battery',
      (t) async {
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.dark),
      home: const Scaffold(
        body: BandStatusCard(
          snapshot: BandSnapshot(
              paired: true,
              generation: 'gen4',
              connection: 'connected',
              wristOn: true,
              batteryPct: 15,
              charging: false),
        ),
      ),
    ));
    expect(find.textContaining('WHOOP 4.0'), findsOneWidget);
    expect(find.textContaining('Connected'), findsOneWidget);
    expect(find.text('15%'), findsOneWidget);
    expect(find.text('Charge now'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
