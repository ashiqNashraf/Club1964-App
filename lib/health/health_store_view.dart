// health_store_view.dart — what the phone's health store said, ready to show.
//
// Reads back the rows [ImportedMeasurementImporter] stored: the newest of each
// body / overnight kind, and last night's sleep. Every value keeps the name of
// the app or device that measured it; nothing here is blended with a band
// number.

import '../data/day_label.dart';
import '../data/db.dart';
import 'health_measurement_import.dart';

/// One stored reading: its value, who measured it, and when (epoch seconds).
typedef StoreReading = ({double value, String source, int ts});

class StoreSnapshot {
  /// Newest reading per kind (`kKindWeight`, `kKindSpo2`, …).
  final Map<String, StoreReading> latest;

  /// Minutes asleep on the newest night the store has, from one source.
  final ({double min, String source, String day})? night;

  const StoreSnapshot({this.latest = const {}, this.night});

  bool get isEmpty => latest.isEmpty && night == null;

  static const bodyKinds = [kKindWeight, kKindBmi, kKindBodyFat, kKindLeanMass];
  static const nightKinds = [kKindSpo2, kKindRespRate];

  static Future<StoreSnapshot> load() async {
    final latest = <String, StoreReading>{};
    try {
      for (final k in [...bodyKinds, ...nightKinds]) {
        final rows = await LocalDb.importedMeasurements(k, limit: 1);
        if (rows.isEmpty) continue;
        final r = rows.first;
        latest[k] = (
          value: (r['value'] as num).toDouble(),
          source: r['source']?.toString() ?? '',
          ts: (r['ts'] as num).toInt(),
        );
      }
      final sleep = await LocalDb.importedMeasurements(kKindSleep, limit: 400);
      return StoreSnapshot(latest: latest, night: newestNight(sleep));
    } catch (_) {
      return StoreSnapshot(latest: latest);
    }
  }
}

/// PURE: the newest night in [rows] (asleep stretches, newest first), as the
/// one source that recorded the most sleep that night. Sources are never
/// added together: a phone and a watch both logging one night is one night.
({double min, String source, String day})? newestNight(
    List<Map<String, dynamic>> rows) {
  final byDay = <String, Map<String, double>>{};
  for (final r in rows) {
    final ts = r['ts'];
    final v = r['value'];
    if (ts is! num || v is! num) continue;
    final day = dayLabelOf(DateTime.fromMillisecondsSinceEpoch(ts.toInt() * 1000));
    final src = r['source']?.toString() ?? '';
    final m = byDay.putIfAbsent(day, () => {});
    m[src] = (m[src] ?? 0) + v.toDouble();
  }
  if (byDay.isEmpty) return null;
  final day = byDay.keys.reduce((a, b) => a.compareTo(b) >= 0 ? a : b);
  final best =
      byDay[day]!.entries.reduce((a, b) => a.value >= b.value ? a : b);
  return (min: best.value, source: best.key, day: day);
}

/// PURE: the night [day] (the wake day) in [rows], picked like
/// [newestNight]; null when the store has nothing for it.
({double min, String source, String day})? storeNightOn(
        List<Map<String, dynamic>> rows, String day) =>
    newestNight([
      for (final r in rows)
        if (r['ts'] is num &&
            dayLabelOf(DateTime.fromMillisecondsSinceEpoch(
                    (r['ts'] as num).toInt() * 1000)) ==
                day)
          r,
    ]);

/// The store's night for [day], read from the imported rows.
Future<({double min, String source, String day})?> loadStoreNight(
    String day) async {
  try {
    return storeNightOn(
        await LocalDb.importedMeasurements(kKindSleep, limit: 2000), day);
  } catch (_) {
    return null;
  }
}

/// One kind's history, analysed on the phone: how much there is, its overall
/// average, the last 30 days against the 30 before, and its range.
class StoreTrend {
  final String kind;
  final int n;
  final Set<String> sources;
  final int firstTs;
  final double mean, min, max;
  final double? recent, prior;
  const StoreTrend({
    required this.kind,
    required this.n,
    required this.sources,
    required this.firstTs,
    required this.mean,
    required this.min,
    required this.max,
    this.recent,
    this.prior,
  });
}

/// PURE: [rows] (`ts` seconds, `value`, `source`) as a [StoreTrend], or null
/// below [minN] readings. Sleep is summed per night and source first, then the
/// longest source per night stands for that night, as [newestNight] does.
StoreTrend? storeTrendOf(String kind, List<Map<String, dynamic>> rows,
    {required int nowTs, int minN = 7}) {
  var pts = <(int, double, String)>[
    for (final r in rows)
      if (r['ts'] is num && r['value'] is num)
        ((r['ts'] as num).toInt(), (r['value'] as num).toDouble(),
            r['source']?.toString() ?? ''),
  ];
  if (kind == kKindSleep) {
    final byNight = <String, Map<String, (int, double)>>{};
    for (final (ts, v, src) in pts) {
      final day =
          dayLabelOf(DateTime.fromMillisecondsSinceEpoch(ts * 1000));
      final m = byNight.putIfAbsent(day, () => {});
      final cur = m[src];
      m[src] = (cur == null || ts > cur.$1 ? ts : cur.$1, (cur?.$2 ?? 0) + v);
    }
    pts = [
      for (final m in byNight.values)
        () {
          final best = m.entries.reduce((a, b) => a.value.$2 >= b.value.$2 ? a : b);
          return (best.value.$1, best.value.$2, best.key);
        }(),
    ];
  }
  if (pts.length < minN) return null;
  double avg(Iterable<double> v) => v.reduce((a, b) => a + b) / v.length;
  const day = 86400;
  final recent = [for (final p in pts) if (p.$1 > nowTs - 30 * day) p.$2];
  final prior = [
    for (final p in pts)
      if (p.$1 <= nowTs - 30 * day && p.$1 > nowTs - 60 * day) p.$2
  ];
  final values = [for (final p in pts) p.$2];
  return StoreTrend(
    kind: kind,
    n: pts.length,
    sources: {for (final p in pts) p.$3},
    firstTs: pts.map((p) => p.$1).reduce((a, b) => a < b ? a : b),
    mean: avg(values),
    min: values.reduce((a, b) => a < b ? a : b),
    max: values.reduce((a, b) => a > b ? a : b),
    recent: recent.length >= 3 ? avg(recent) : null,
    prior: prior.length >= 3 ? avg(prior) : null,
  );
}

/// Every kind with enough history, read from the store's imported rows.
Future<List<StoreTrend>> loadStoreTrends({DateTime? now}) async {
  final nowTs = (now ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
  const kinds = [
    kKindRhr,
    kKindHrv,
    kKindSleep,
    kKindSpo2,
    kKindRespRate,
    kKindWeight,
    kKindBodyFat,
  ];
  // One read for every kind: the Health tab opens with it.
  final List<Map<String, dynamic>> all;
  try {
    all = await LocalDb.importedMeasurementsIn(kinds);
  } catch (_) {
    return const [];
  }
  return [
    for (final k in kinds)
      if (storeTrendOf(k, [for (final r in all) if (r['kind'] == k) r],
              nowTs: nowTs)
          case final t?)
        t,
  ];
}
