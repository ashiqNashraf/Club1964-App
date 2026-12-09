// auto_health_sync.dart — bring in everything the phone's health store will
// share, by itself, every time the app comes to the foreground.
//
// The owner's ask was plain: whatever Apple Health has, fetch it
// automatically. Three readers already exist, each behind its own button:
// workouts (Workout › History), resting heart rate for the usual range, and
// cuff / meter / thermometer readings (Your data › From your phone). This
// runs all three on the foreground cadence, throttled, and never prompts.
//
// Permission is asked ONCE, on the user's tap ([connect]). After that a
// cadence pass only reads. HealthKit hides READ grants, and a read without a
// grant returns an empty list, so an ungranted pass stores nothing; every
// reader already treats an empty read as "nothing to add", never as "delete".
//
// What each reader is ALLOWED to become is unchanged: imported resting HR
// shapes the usual range and never a day; measurements are display-only with
// their source named. Nothing here writes a night or a score.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auto_workout_import.dart';
import 'health_import_state.dart';
import 'health_measurement_import.dart';
import 'health_rhr_seed.dart';
import 'health_workout_import.dart';

const String kAutoHealthSyncPref = 'health_auto_sync_all';
const String kAutoHealthSyncLastMs = 'health_auto_sync_last_ms';

/// Six hours between full reads: resting HR and hand-taken readings change a
/// few times a day at most, and the store is not hammered on every unlock.
const int kAutoHealthSyncIntervalMinutes = 360;

/// PURE: whether a pass may read now.
bool shouldAutoHealthSync({
  required bool enabled,
  required DateTime? lastAttempt,
  required DateTime now,
  int intervalMinutes = kAutoHealthSyncIntervalMinutes,
}) {
  if (!enabled) return false;
  if (lastAttempt == null) return true;
  return now.difference(lastAttempt).inMinutes >= intervalMinutes;
}

/// What a pass brought in.
class AutoHealthSyncResult {
  final int workouts;
  final int readings;
  final bool rhrSeeded;
  const AutoHealthSyncResult(
      {this.workouts = 0, this.readings = 0, this.rhrSeeded = false});
}

class AutoHealthSync {
  AutoHealthSync._();

  /// DEFAULT ON. Until [connect] has been tapped the store hands back empty
  /// reads, so a default-on pass costs nothing and asks nothing.
  static Future<bool> isEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(kAutoHealthSyncPref) ??
      true;

  static Future<void> setEnabled(bool on) async =>
      (await SharedPreferences.getInstance()).setBool(kAutoHealthSyncPref, on);

  /// The ONE place permission is asked: from a tap. Requests read access for
  /// every reader, turns the sync on, and runs a pass straight away. Returns
  /// that pass's result, or null when the store refused everything.
  static Future<AutoHealthSyncResult?> connect() async {
    final w = HealthWorkoutImporter();
    final r = RhrSeedImporter();
    final m = ImportedMeasurementImporter();
    final ok = [
      await w.requestPermission(),
      await r.requestPermission(),
      await m.requestPermission(),
    ];
    if (!ok.contains(true)) return null;
    await setEnabled(true);
    await AutoWorkoutImport.setEnabled(true);
    return runNow(prompt: true);
  }

  /// Cadence entry point. Safe to call unawaited; never prompts.
  static Future<AutoHealthSyncResult?> maybeRun(
      {DateTime Function()? nowFn}) async {
    try {
      final now = (nowFn ?? DateTime.now)();
      final prefs = await SharedPreferences.getInstance();
      final lastMs = prefs.getInt(kAutoHealthSyncLastMs);
      if (!shouldAutoHealthSync(
        enabled: await isEnabled(),
        lastAttempt:
            lastMs == null ? null : DateTime.fromMillisecondsSinceEpoch(lastMs),
        now: now,
      )) {
        return null;
      }
      return runNow(now: now);
    } catch (e) {
      debugPrint('[auto_health_sync] $e');
      return null;
    }
  }

  /// One full pass over every reader. Each reader fails on its own: a store
  /// refusing measurements must not stop workouts coming in.
  static Future<AutoHealthSyncResult> runNow(
      {DateTime? now, bool prompt = false}) async {
    final at = now ?? DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(kAutoHealthSyncLastMs, at.millisecondsSinceEpoch);
    var workouts = 0, readings = 0;
    var seeded = false;
    try {
      final res = await HealthWorkoutImporter().sync(prompt: prompt);
      workouts = res.workouts;
      if (workouts > 0) await markImported(HealthImport.workouts);
    } catch (e) {
      debugPrint('[auto_health_sync] workouts: $e');
    }
    try {
      seeded = await RhrSeedImporter().seed() != null;
    } catch (e) {
      debugPrint('[auto_health_sync] rhr: $e');
    }
    try {
      readings = await ImportedMeasurementImporter().sync();
    } catch (e) {
      debugPrint('[auto_health_sync] readings: $e');
    }
    return AutoHealthSyncResult(
        workouts: workouts, readings: readings, rhrSeeded: seeded);
  }
}
