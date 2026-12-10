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
