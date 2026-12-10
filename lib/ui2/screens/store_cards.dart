// store_cards.dart — Apple Health / Health Connect readings on Today and
// Health, each with the name of whatever measured it.

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../data/day_label.dart' show dayLabelOf;
import '../../health/health_import_state.dart' show storeName;
import '../../health/health_measurement_import.dart';
import '../../health/health_store_view.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/decimal_text.dart' show displayFixed;
import '../ui2.dart';
import 'home_screen.dart' show prettyDay;
import 'today_cards.dart' show metricDisc;

/// The icon, colour, label and text of one stored reading.
(IconData, Color, String, String) storeRowOf(
    AppLocalizations? l, String kind, double v) {
  return switch (kind) {
    kKindWeight => (LucideIcons.scale, C.blue,
        l?.journalComposeWeightLabel ?? 'Weight', '${displayFixed(v, 1)} kg'),
    kKindBmi => (LucideIcons.gauge, C.teal, 'BMI', displayFixed(v, 1)),
    kKindBodyFat => (LucideIcons.percent, C.orange,
        l?.storeBodyFat ?? 'Body fat', '${displayFixed(v, 1)}%'),
    kKindLeanMass => (LucideIcons.dumbbell, C.green,
        l?.storeLeanMass ?? 'Lean mass', '${displayFixed(v, 1)} kg'),
    kKindSpo2 => (LucideIcons.droplet, C.blue,
        l?.wearableRowSpo2 ?? 'Blood oxygen', '${v.round()}%'),
    kKindRespRate => (LucideIcons.wind, C.teal,
        l?.healthRowRespRate ?? 'Respiratory rate',
        '${displayFixed(v, 1)} br/min'),
    _ => (LucideIcons.circleHelp, C.n500, kind, displayFixed(v, 1)),
  };
}

String _hm(double min) {
  final m = min.round();
  return '${m ~/ 60}h ${(m % 60).toString().padLeft(2, '0')}m';
}

/// One row: icon disc, label over "source · day", value on the right.
Widget _row(BuildContext c, IconData icon, Color hue, String label,
    String sub, String value) {
  final p = P.of(c);
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: S.x2),
    child: Row(children: [
      metricDisc(c, icon, hue),
      const SizedBox(width: S.x3),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: F.body.copyWith(color: p.ink)),
          Text(sub, style: F.cap.copyWith(color: p.ink3)),
        ]),
      ),
      Text(value,
          style: F.body.copyWith(color: p.ink, fontWeight: FontWeight.w600)),
    ]),
  );
}

String _dayOf(AppLocalizations? l, int ts) =>
    prettyDay(dayLabelOf(DateTime.fromMillisecondsSinceEpoch(ts * 1000)), l);

/// Self-loading when [data] is null; the gallery hands it a snapshot.
abstract class _StoreCard extends StatefulWidget {
  final StoreSnapshot? data;
  const _StoreCard({super.key, this.data});
}

abstract class _StoreCardState<T extends _StoreCard> extends State<T> {
  late Future<StoreSnapshot> _f = widget.data != null
      ? Future.value(widget.data!)
      : StoreSnapshot.load();

  @override
  void didUpdateWidget(T old) {
    super.didUpdateWidget(old);
    if (widget.data != old.data && widget.data != null) {
      _f = Future.value(widget.data!);
    }
  }

  Widget body(BuildContext c, StoreSnapshot s);

  @override
  Widget build(BuildContext c) => FutureBuilder<StoreSnapshot>(
      future: _f,
      builder: (c, snap) => snap.data == null
          ? const SizedBox.shrink()
          : body(c, snap.data!));
}

/// Body composition from a scale or another app: weight, BMI, body fat and
/// lean mass, newest of each.
class BodyCard extends _StoreCard {
  const BodyCard({super.key, super.data});
  @override
  State<BodyCard> createState() => _BodyCardState();
}

class _BodyCardState extends _StoreCardState<BodyCard> {
  @override
  Widget body(BuildContext c, StoreSnapshot s) {
    final p = P.of(c);
    final l = AppLocalizations.of(c);
    final rows = [
      for (final k in StoreSnapshot.bodyKinds)
        if (s.latest[k] case final r?) (k, r),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: S.x3),
      child: Surface(
        key: const ValueKey('health-body'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            metricDisc(c, LucideIcons.personStanding, C.pink, size: 36),
            const SizedBox(width: S.x3),
            Text(l?.storeBodyTitle ?? 'Body',
                style: F.head.copyWith(color: p.ink)),
          ]),
          const SizedBox(height: S.x2),
          for (final (k, r) in rows)
            Builder(builder: (c) {
              final (icon, hue, label, text) = storeRowOf(l, k, r.value);
              return _row(c, icon, hue, label,
                  '${r.source} · ${_dayOf(l, r.ts)}', text);
            }),
        ]),
      ),
    );
  }
}

/// Last night and the overnight readings as the phone's health store has
/// them, from a watch or another app, each named.
class HealthStoreCard extends _StoreCard {
  const HealthStoreCard({super.key, super.data});
  @override
  State<HealthStoreCard> createState() => _HealthStoreCardState();
}

class _HealthStoreCardState extends _StoreCardState<HealthStoreCard> {
  @override
  Widget body(BuildContext c, StoreSnapshot s) {
    final p = P.of(c);
    final l = AppLocalizations.of(c);
    final night = s.night;
    final rows = [
      for (final k in StoreSnapshot.nightKinds)
        if (s.latest[k] case final r?) (k, r),
    ];
    if (night == null && rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: S.x3),
      child: Surface(
        key: const ValueKey('home-health-store'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            metricDisc(c, LucideIcons.heartPulse, C.red, size: 36),
            const SizedBox(width: S.x3),
            Expanded(
              child: Text(l?.storeCardTitle(storeName) ?? 'From $storeName',
                  style: F.head.copyWith(color: p.ink)),
            ),
          ]),
          const SizedBox(height: S.x2),
          if (night != null)
            _row(c, LucideIcons.moon, C.indigo,
                l?.homeRingSleep ?? 'Sleep',
                '${night.source} · ${prettyDay(night.day, l)}', _hm(night.min)),
          for (final (k, r) in rows)
            Builder(builder: (c) {
              final (icon, hue, label, text) = storeRowOf(l, k, r.value);
              return _row(c, icon, hue, label,
                  '${r.source} · ${_dayOf(l, r.ts)}', text);
            }),
        ]),
      ),
    );
  }
}
