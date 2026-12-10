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
import 'body_screen.dart' show BodyAnalysisScreen;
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
    kKindRhr => (LucideIcons.heart, C.red,
        l?.healthRowRestingHr ?? 'Resting heart rate', '${v.round()} bpm'),
    kKindHrv => (LucideIcons.activity, C.purple, l?.healthRowHrv ?? 'HRV',
        '${v.round()} ms'),
    kKindSleep => (LucideIcons.moon, C.indigo, l?.homeRingSleep ?? 'Sleep',
        _hm(v)),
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
    void open() => Navigator.of(c).push(
        MaterialPageRoute<void>(builder: (_) => const BodyAnalysisScreen()));
    // Club 1964: with no scale readings the card still leads to the body
    // screen, which shows the fitness age and says what fills the rest in.
    // Hiding it left the screen with no way in.
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: S.x3),
        child: Surface(
          key: const ValueKey('health-body-empty'),
          onTap: open,
          child: Row(children: [
            metricDisc(c, LucideIcons.personStanding, C.pink, size: 36),
            const SizedBox(width: S.x3),
            Expanded(
              child:
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l?.bodyAnalysisTitle ?? 'Body analysis',
                    style: F.head.copyWith(color: p.ink)),
                Text(l?.bodyAnalysisRowSub ?? 'Weight, body fat and fitness age',
                    style: F.cap.copyWith(color: p.ink3)),
              ]),
            ),
            Icon(LucideIcons.chevronRight, size: 18, color: p.ink3),
          ]),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: S.x3),
      child: Surface(
        key: const ValueKey('health-body'),
        semanticLabel: l?.bodyAnalysisOpen ?? 'See body analysis',
        onTap: open,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            metricDisc(c, LucideIcons.personStanding, C.pink, size: 36),
            const SizedBox(width: S.x3),
            Expanded(
              child: Text(l?.storeBodyTitle ?? 'Body',
                  style: F.head.copyWith(color: p.ink)),
            ),
            Icon(LucideIcons.chevronRight, size: 18, color: p.ink3),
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

/// Which way is better for a kind: 1 higher, -1 lower, 0 no side.
int _betterWay(String kind) => switch (kind) {
      kKindHrv || kKindSleep || kKindSpo2 => 1,
      kKindRhr => -1,
      _ => 0,
    };

/// Everything Apple Health / Health Connect already held, analysed on the
/// phone: per kind, how much history, its average, the last 30 days against
/// the 30 before, its range, and who measured it.
class HealthHistoryCard extends StatefulWidget {
  final List<StoreTrend>? trends;
  const HealthHistoryCard({super.key, this.trends});

  @override
  State<HealthHistoryCard> createState() => _HealthHistoryCardState();
}

class _HealthHistoryCardState extends State<HealthHistoryCard> {
  late final Future<List<StoreTrend>> _f = widget.trends != null
      ? Future.value(widget.trends!)
      : loadStoreTrends();

  @override
  Widget build(BuildContext c) => FutureBuilder<List<StoreTrend>>(
        future: _f,
        builder: (c, snap) {
          final t = snap.data;
          if (t == null || t.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: S.x3),
            child: _body(c, t),
          );
        },
      );

  Widget _body(BuildContext c, List<StoreTrend> trends) {
    final p = P.of(c);
    final l = AppLocalizations.of(c);
    final total = trends.fold<int>(0, (a, t) => a + t.n);
    final first = trends.map((t) => t.firstTs).reduce((a, b) => a < b ? a : b);
    return Surface(
      key: const ValueKey('health-store-history'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          metricDisc(c, LucideIcons.history, C.teal, size: 36),
          const SizedBox(width: S.x3),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      l?.storeHistoryTitle(storeName) ??
                          'Your $storeName history',
                      style: F.head.copyWith(color: p.ink)),
                  Text(
                      l?.storeHistorySub('$total', _dayOf(l, first)) ??
                          '$total readings since ${_dayOf(l, first)}, '
                              'analysed on this phone',
                      style: F.cap.copyWith(color: p.ink3)),
                ]),
          ),
        ]),
        const SizedBox(height: S.x2),
        for (final t in trends)
          Builder(builder: (c) {
            final (icon, hue, label, avg) = storeRowOf(l, t.kind, t.mean);
            final recent = t.recent == null
                ? null
                : storeRowOf(l, t.kind, t.recent!).$4;
            final lo = storeRowOf(l, t.kind, t.min).$4;
            final hi = storeRowOf(l, t.kind, t.max).$4;
            final r = t.recent, pr = t.prior;
            final way = _betterWay(t.kind);
            final moved = r != null && pr != null && (r - pr).abs() > pr.abs() * .02;
            final good = moved && way != 0 ? ((r > pr) == (way > 0)) : null;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: S.x2),
              child: Row(children: [
                metricDisc(c, icon, hue),
                const SizedBox(width: S.x3),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: F.body.copyWith(color: p.ink)),
                        Text(
                            [
                              l?.storeHistoryAvg(avg) ?? 'Average $avg',
                              if (recent != null)
                                l?.storeHistoryRecent(recent) ??
                                    'last 30 days $recent',
                              '$lo – $hi',
                            ].join(' · '),
                            style: F.cap.copyWith(color: p.ink2)),
                        Text(
                            l?.storeHistoryFrom('${t.n}', t.sources.join(', ')) ??
                                '${t.n} readings · ${t.sources.join(', ')}',
                            style: F.cap.copyWith(color: p.ink3)),
                      ]),
                ),
                if (moved)
                  Icon(r > pr ? LucideIcons.trendingUp : LucideIcons.trendingDown,
                      size: 18,
                      color: p.on(good == null
                          ? C.n500
                          : good
                              ? C.green
                              : C.gold)),
              ]),
            );
          }),
      ]),
    );
  }
}

/// A night the band did not record, as Apple Health / Health Connect has it
/// (a watch, the phone, another app), named and never scored: the store's
/// sleep is shown, not blended into the band's numbers.
class StoreNightCard extends StatefulWidget {
  final String day;

  /// Gallery only: the night to show instead of reading the store.
  final ({double min, String source, String day})? night;
  const StoreNightCard({super.key, required this.day, this.night});

  @override
  State<StoreNightCard> createState() => _StoreNightCardState();
}

class _StoreNightCardState extends State<StoreNightCard> {
  late Future<({double min, String source, String day})?> _f = _load();

  Future<({double min, String source, String day})?> _load() =>
      widget.night != null ? Future.value(widget.night) : loadStoreNight(widget.day);

  @override
  void didUpdateWidget(StoreNightCard old) {
    super.didUpdateWidget(old);
    if (old.day != widget.day || old.night != widget.night) _f = _load();
  }

  @override
  Widget build(BuildContext c) => FutureBuilder(
        future: _f,
        builder: (c, snap) {
          final n = snap.data;
          if (n == null) return const SizedBox.shrink();
          final p = P.of(c);
          final l = AppLocalizations.of(c);
          return Padding(
            padding: const EdgeInsets.only(top: S.x3),
            child: Surface(
              key: const ValueKey('sleep-store-night'),
              child: Row(children: [
                metricDisc(c, LucideIcons.moon, C.indigo, size: 36),
                const SizedBox(width: S.x3),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            l?.storeNightTitle(storeName) ??
                                '$storeName has this night',
                            style: F.head.copyWith(color: p.ink)),
                        Text(
                            l?.storeNightBody(_hm(n.min), n.source) ??
                                '${_hm(n.min)} asleep, from ${n.source}. '
                                    'Shown as recorded; not scored.',
                            style: F.cap.copyWith(color: p.ink3)),
                      ]),
                ),
              ]),
            ),
          );
        },
      );
}
