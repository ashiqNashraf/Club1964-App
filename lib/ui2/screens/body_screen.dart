// body_screen.dart — Club 1964: body analysis and fitness age.
//
// Body analysis is the scale's readings over time (weight, BMI, body fat, lean
// mass) as Apple Health / Health Connect hold them, each with the device that
// measured it. Nothing here is blended with a band number.
//
// Fitness age is a lookup of the newest VO2max — the app's own estimate from a
// GPS run, or an Apple Watch's — on the HUNT reference table
// (compute/fitness_age.dart). A watch's VO2max is a reading from that watch,
// so the card names it; the result feeds no score anywhere.

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../compute/fitness_age.dart';
import '../../data/day_label.dart' show dayLabelOf;
import '../../data/db.dart';
import '../../health/health_import_state.dart' show storeName;
import '../../health/health_measurement_import.dart';
import '../../health/health_store_view.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/decimal_text.dart' show displayFixed;
import '../../state/app_state.dart';
import '../ui2.dart';
import 'home_screen.dart' show prettyDay;
import 'store_cards.dart' show storeRowOf;
import 'today_cards.dart' show metricDisc;

/// Everything the body screen shows, read once.
class BodyData {
  /// Readings per kind, newest first.
  final Map<String, List<StoreReading>> series;

  /// The newest VO2max the app estimated from a GPS run.
  final ({double value, int ts})? runVo2max;

  const BodyData({this.series = const {}, this.runVo2max});

  static const kinds = [...StoreSnapshot.bodyKinds, kKindVo2max];

  static Future<BodyData> load() async {
    final series = <String, List<StoreReading>>{};
    try {
      for (final r in await LocalDb.importedMeasurementsIn(kinds)) {
        final v = r['value'], ts = r['ts'];
        if (v is! num || ts is! num) continue;
        (series[r['kind'].toString()] ??= []).add((
          value: v.toDouble(),
          source: r['source']?.toString() ?? '',
          ts: ts.toInt(),
        ));
      }
    } catch (_) {}
    ({double value, int ts})? run;
    try {
      run = await LocalDb.latestSessionVo2max();
    } catch (_) {}
    return BodyData(series: series, runVo2max: run);
  }

  /// The newer of the run estimate and the newest store reading. [source] is
  /// null for the app's own run.
  ({double value, int ts, String? source})? get vo2max {
    final w = series[kKindVo2max]?.first;
    final r = runVo2max;
    if (w == null && r == null) return null;
    if (w == null || (r != null && r.ts >= w.ts)) {
      return (value: r!.value, ts: r.ts, source: null);
    }
    return (value: w.value, ts: w.ts, source: w.source);
  }

  bool get hasBody =>
      StoreSnapshot.bodyKinds.any((k) => series[k]?.isNotEmpty ?? false);
}

String _dayOf(AppLocalizations? l, int ts) =>
    prettyDay(dayLabelOf(DateTime.fromMillisecondsSinceEpoch(ts * 1000)), l);

/// The user's sex and age from the profile, or nulls.
({String? sex, int? age}) _profileOf(BuildContext c) {
  try {
    final u = Provider.of<AppState>(c, listen: false).user;
    return (sex: u?['sex']?.toString(), age: (u?['age'] as num?)?.round());
  } catch (_) {
    return (sex: null, age: null);
  }
}

/// Fitness age. [compact] hides the card entirely when there is nothing to
/// show and adds its own top gap (the Health tab); the body screen shows what
/// is missing instead.
class FitnessAgeCard extends StatefulWidget {
  final BodyData? data;
  final String? sex;
  final int? ageYears;
  final bool compact;
  final VoidCallback? onTap;

  const FitnessAgeCard({
    super.key,
    this.data,
    this.sex,
    this.ageYears,
    this.compact = false,
    this.onTap,
  });

  @override
  State<FitnessAgeCard> createState() => _FitnessAgeCardState();
}

class _FitnessAgeCardState extends State<FitnessAgeCard> {
  late Future<BodyData> _f =
      widget.data != null ? Future.value(widget.data!) : BodyData.load();

  @override
  void didUpdateWidget(FitnessAgeCard old) {
    super.didUpdateWidget(old);
    if (widget.data != old.data && widget.data != null) {
      _f = Future.value(widget.data!);
    }
  }

  @override
  Widget build(BuildContext c) => FutureBuilder<BodyData>(
      future: _f,
      builder: (c, snap) {
        final d = snap.data;
        if (d == null) return const SizedBox.shrink();
        return _card(c, d);
      });

  Widget _card(BuildContext c, BodyData d) {
    final p = P.of(c);
    final l = AppLocalizations.of(c);
    final vo2 = d.vo2max;
    final fa = vo2 == null ? null : fitnessAgeOf(vo2.value, widget.sex);
    if (widget.compact && fa == null) return const SizedBox.shrink();

    final String big;
    String? vs;
    if (fa == null) {
      big = '—';
    } else if (fa.younger) {
      big = l?.fitnessAgeYounger('${fa.age}') ?? '${fa.age} or younger';
    } else if (fa.older) {
      big = l?.fitnessAgeOlder('${fa.age}') ?? '${fa.age} or older';
    } else {
      big = '${fa.age}';
      final real = widget.ageYears;
      if (real != null && real > 0) {
        final diff = fa.age - real;
        vs = diff == 0
            ? (l?.fitnessAgeVsSame ?? 'The same as your age')
            : diff < 0
                ? (l?.fitnessAgeVsYounger('${-diff}') ??
                    '${-diff} yr younger than your age')
                : (l?.fitnessAgeVsOlder('$diff') ??
                    '$diff yr older than your age');
      }
    }

    final String foot;
    if (vo2 == null) {
      foot = l?.fitnessAgeNeedVo2 ??
          'Needs a VO2max. Record a run with GPS in the app, or let an Apple '
              'Watch measure one.';
    } else if (fa == null) {
      foot = l?.fitnessAgeNeedSex ??
          'Set your sex in your profile to see your fitness age.';
    } else {
      final src = vo2.source ?? (l?.fitnessAgeYourRun ?? 'your run');
      final from = l?.fitnessAgeFrom(
              displayFixed(vo2.value, 1), src, _dayOf(l, vo2.ts)) ??
          'VO2max ${displayFixed(vo2.value, 1)} from $src, ${_dayOf(l, vo2.ts)}';
      foot = '$from\n${l?.fitnessAgeHow ?? 'The age whose average VO2max '
          'matches yours, among 3,816 healthy adults in Norway (HUNT study).'}';
    }

    final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        metricDisc(c, LucideIcons.hourglass, C.teal, size: 36),
        const SizedBox(width: S.x3),
        Expanded(
          child: Text(l?.fitnessAgeTitle ?? 'Fitness age',
              style: F.head.copyWith(color: p.ink)),
        ),
        if (widget.onTap != null)
          Icon(LucideIcons.chevronRight, size: 18, color: p.ink3),
      ]),
      const SizedBox(height: S.x3),
      Text(big, style: F.n34.copyWith(color: fa == null ? p.ink3 : p.ink)),
      if (vs != null) ...[
        const SizedBox(height: 2),
        Text(vs, style: F.body.copyWith(color: p.on(C.teal))),
      ],
      const SizedBox(height: S.x2),
      Text(foot, style: F.cap.copyWith(color: p.ink3)),
    ]);
    final card = Surface(
      key: const ValueKey('fitness-age'),
      onTap: widget.onTap,
      child: body,
    );
    // On the Health tab it sits under the Body card, which owns no gap below.
    return widget.compact
        ? Padding(padding: const EdgeInsets.only(top: S.x3), child: card)
        : card;
  }
}

/// One body measurement over time: newest value, its source and day, the
/// change against the reading nearest 30 days before it, and the line.
class BodyTrendCard extends StatelessWidget {
  final String kind;

  /// Newest first.
  final List<StoreReading> readings;

  const BodyTrendCard(this.kind, this.readings, {super.key});

  /// PURE: newest reading minus the newest one at least 30 days older, or
  /// null without one.
  static double? change30(List<StoreReading> r) {
    if (r.isEmpty) return null;
    final cut = r.first.ts - 30 * 86400;
    for (final x in r) {
      if (x.ts <= cut) return r.first.value - x.value;
    }
    return null;
  }

  /// PURE: one value per day, oldest first, newest reading of each day, over
  /// the [days] before the newest reading. Days without one are null so the
  /// line breaks rather than inventing a value.
  static List<double?> daily(List<StoreReading> r, {int days = 90}) {
    if (r.isEmpty) return const [];
    final end = DateTime.fromMillisecondsSinceEpoch(r.first.ts * 1000);
    final endDay = DateTime(end.year, end.month, end.day);
    final out = List<double?>.filled(days, null);
    for (final x in r.reversed) {
      final t = DateTime.fromMillisecondsSinceEpoch(x.ts * 1000);
      final i =
          days - 1 - endDay.difference(DateTime(t.year, t.month, t.day)).inDays;
      if (i >= 0 && i < days) out[i] = x.value;
    }
    final first = out.indexWhere((v) => v != null);
    return first <= 0 ? out : out.sublist(first);
  }

  @override
  Widget build(BuildContext c) {
    if (readings.isEmpty) return const SizedBox.shrink();
    final p = P.of(c);
    final l = AppLocalizations.of(c);
    final newest = readings.first;
    final (icon, hue, label, text) = kind == kKindVo2max
        ? (LucideIcons.wind, C.teal, l?.vo2maxLabel ?? 'VO2max',
            displayFixed(newest.value, 1))
        : storeRowOf(l, kind, newest.value);
    final ch = change30(readings);
    final String chText;
    if (ch == null) {
      chText = '';
    } else if (ch.abs() < .05) {
      chText = l?.bodyNoChange30 ?? 'No change in 30 days';
    } else {
      final unit = switch (kind) {
        kKindWeight || kKindLeanMass => ' kg',
        kKindBodyFat => ' pt',
        _ => '',
      };
      final d = '${ch > 0 ? '+' : '−'}${displayFixed(ch.abs(), 1)}$unit';
      chText = l?.bodyChange30(d) ?? '$d in 30 days';
    }
    final line = daily(readings);
    final points = line.where((v) => v != null).length;
    return Surface(
      key: ValueKey('body-$kind'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          metricDisc(c, icon, hue),
          const SizedBox(width: S.x3),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: F.body.copyWith(color: p.ink)),
              Text('${newest.source} · ${_dayOf(l, newest.ts)}',
                  style: F.cap.copyWith(color: p.ink3)),
            ]),
          ),
          const SizedBox(width: S.x2),
          Text(text,
              style:
                  F.body.copyWith(color: p.ink, fontWeight: FontWeight.w600)),
        ]),
        if (chText.isNotEmpty) ...[
          const SizedBox(height: S.x2),
          Text(chText, style: F.cap.copyWith(color: p.ink2)),
        ],
        if (points >= 2) ...[
          const SizedBox(height: S.x3),
          SizedBox(
            height: 56,
            width: double.infinity,
            child: CustomPaint(
                painter: LineChart(line, p.on(hue), fill: false, dots: true)),
          ),
        ],
      ]),
    );
  }
}

/// The body analysis screen: fitness age, then each body measurement over
/// time. Reads the database, so it is a screen, not a gallery component.
class BodyAnalysisScreen extends StatefulWidget {
  const BodyAnalysisScreen({super.key});

  @override
  State<BodyAnalysisScreen> createState() => _BodyAnalysisScreenState();
}

class _BodyAnalysisScreenState extends State<BodyAnalysisScreen> {
  final _f = BodyData.load();

  @override
  Widget build(BuildContext c) {
    final p = P.of(c);
    final l = AppLocalizations.of(c);
    final prof = _profileOf(c);
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: S.x4),
            child: NavBar(l?.bodyAnalysisTitle ?? 'Body analysis'),
          ),
          Expanded(
            child: FutureBuilder<BodyData>(
              future: _f,
              builder: (c, snap) {
                final d = snap.data;
                if (d == null) return const SizedBox.shrink();
                return ListView(
                  padding: const EdgeInsets.all(S.x4),
                  children: [
                    FitnessAgeCard(
                        data: d, sex: prof.sex, ageYears: prof.age),
                    for (final k in BodyData.kinds)
                      if (d.series[k]?.isNotEmpty ?? false) ...[
                        const SizedBox(height: S.x3),
                        BodyTrendCard(k, d.series[k]!),
                      ],
                    if (!d.hasBody) ...[
                      const SizedBox(height: S.x3),
                      StatusCard(
                        l?.bodyAnalysisTitle ?? 'Body analysis',
                        l?.bodyAnalysisEmpty(storeName) ??
                            'No body readings yet. A scale that writes to '
                                '$storeName fills this in.',
                        icon: LucideIcons.scale,
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}
