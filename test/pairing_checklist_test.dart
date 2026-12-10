import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openstrap_edge/l10n/app_localizations.dart';
import 'package:openstrap_edge/ui2/onboarding/pairing.dart';

import 'support/pair_ui_support.dart';

void main() {
  final l = lookupAppLocalizations(const Locale('en'));
  const list = ValueKey('pair-checklist');

  Future<void> pump(WidgetTester t, PairPhase phase,
          {double textScale = 1}) =>
      pumpPair(
          t, PairingView(phase: phase, onPair: () {}, onSkip: () {}),
          size: const Size(412, 2400),
          textScale: textScale,
          // The spinner never settles.
          settle: phase != PairPhase.scanning);

  testWidgets('before the first scan: free the band from other apps',
      (t) async {
    await pump(t, PairPhase.idle);
    expect(find.byKey(list), findsOneWidget);
    expect(find.text(l.pairChecklistTitle), findsOneWidget);
    expect(find.text(l.pairChecklistOtherApp), findsOneWidget);
    expect(find.text(l.pairChecklistForget), findsOneWidget);
    expect(find.text(l.pairChecklistWake), findsNothing,
        reason: 'the idle text already says how to wake the band');
  });

  testWidgets('an empty picker that was closed gets all three steps',
      (t) async {
    await pump(t, PairPhase.cancelled);
    expect(find.text(l.pairChecklistNotInList), findsOneWidget);
    expect(find.text(l.pairChecklistWake), findsOneWidget);
    expect(find.text('3.'), findsOneWidget);
  });

  testWidgets('no checklist while searching or once paired', (t) async {
    for (final phase in [PairPhase.scanning, PairPhase.paired]) {
      await pump(t, phase);
      expect(find.byKey(list), findsNothing, reason: phase.name);
    }
  });

  testWidgets('fits at 3.1x text', (t) async {
    await pump(t, PairPhase.cancelled, textScale: 3.1);
    expect(t.takeException(), isNull);
  });
}
