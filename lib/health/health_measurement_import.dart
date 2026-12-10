// Import measurements from devices that are CLEARED to take them.
//
// A blood-pressure cuff measures blood pressure. A CGM measures glucose. A
// thermometer measures core temperature. None of those is a thing this app can
// derive from a wrist, and the honest way for those numbers to sit next to your
// sleep is for the device that is allowed to measure them to measure them, and
// for us to show the reading with that device's name on it.
//
// ⚠️ READ-ONLY INPUTS TO DISPLAY. NEVER TRAINING TARGETS. ⚠️
// Read the guard on `_createImportedMeasurement` in db.dart. It is repeated
// there and here deliberately: the moment a cuff series and a wrist PPG series
// live in one database, the obvious next idea is to fit one to the other, and
// that idea is a cuffless-blood-pressure claim from an uncleared device. These
// rows may be shown beside ours. They may never be regressed against ours, and
// nothing derived may take one as an input.
//
// NEVER BLENDED. There is no combined series, no "your blood pressure" without
// the cuff's name on it, and no averaging of an imported reading with anything
// of ours. The source name is a NOT NULL column for that reason.
//
// This is the ONLY honest route to blood pressure or glucose in this app. Both
// are permanently refused as things OpenStrap computes.

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:health/health.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../data/db.dart';

/// Stable `imported_measurement.kind` keys. Written to the database, so they
/// are contract: rename one and every stored row orphans.
const String kKindSystolic = 'bp_systolic';
const String kKindDiastolic = 'bp_diastolic';
const String kKindGlucose = 'glucose';
const String kKindBodyTemp = 'body_temp';

// Club 1964: the body and overnight readings Apple Health / Health Connect
// hold from a scale, a watch or another app. Same rule as the rest of this
// table: shown with the source's name, never blended into a band number.
const String kKindWeight = 'hs_weight';
const String kKindBmi = 'hs_bmi';
const String kKindBodyFat = 'hs_body_fat';
const String kKindLeanMass = 'hs_lean_mass';
const String kKindSpo2 = 'hs_spo2';
const String kKindRespRate = 'hs_resp_rate';
const String kKindRhr = 'hs_rhr';

/// HRV as the other app measured it: SDNN from Apple Watch, RMSSD from Health
/// Connect. Not the band's RMSSD, and never compared with it as one series.
const String kKindHrv = 'hs_hrv';

/// VO2max (mL·kg⁻¹·min⁻¹) as an Apple Watch estimated it. Read through our own
/// HealthKit bridge (the pinned plugin has no VO2max type). Shown with the
/// watch's name, and the fitness-age card says it used it.
const String kKindVo2max = 'hs_vo2max';

/// One asleep stretch (any stage), its value the minutes it lasted. A night
/// is the sum of one source's stretches that end on that day.
const String kKindSleep = 'hs_sleep';

const Map<HealthDataType, String> kImportedKinds = {
  HealthDataType.BLOOD_PRESSURE_SYSTOLIC: kKindSystolic,
  HealthDataType.BLOOD_PRESSURE_DIASTOLIC: kKindDiastolic,
  HealthDataType.BLOOD_GLUCOSE: kKindGlucose,
  HealthDataType.BODY_TEMPERATURE: kKindBodyTemp,
  HealthDataType.WEIGHT: kKindWeight,
  HealthDataType.BODY_MASS_INDEX: kKindBmi,
  HealthDataType.BODY_FAT_PERCENTAGE: kKindBodyFat,
  HealthDataType.LEAN_BODY_MASS: kKindLeanMass,
  HealthDataType.BLOOD_OXYGEN: kKindSpo2,
  HealthDataType.RESPIRATORY_RATE: kKindRespRate,
  HealthDataType.RESTING_HEART_RATE: kKindRhr,
  HealthDataType.HEART_RATE_VARIABILITY_SDNN: kKindHrv,
  HealthDataType.HEART_RATE_VARIABILITY_RMSSD: kKindHrv,
  HealthDataType.SLEEP_ASLEEP: kKindSleep,
  HealthDataType.SLEEP_LIGHT: kKindSleep,
  HealthDataType.SLEEP_DEEP: kKindSleep,
  HealthDataType.SLEEP_REM: kKindSleep,
};

/// Kinds HealthKit reports as a 0-1 fraction and Health Connect as a percent.
const Set<String> _kPercentKinds = {kKindBodyFat, kKindSpo2};

/// Plausibility bounds per kind, in the plugin's canonical unit (mmHg, mg/dL,
/// °C). A reading outside these is a bad record — a cuff error code, a stuck
/// sensor, a unit mix-up — and it is DROPPED rather than clamped: a clamped
/// reading is a fabricated one, and this is a table of other people's
/// measurements where we have no standing to invent anything.
const Map<String, (double, double)> kImportedBounds = {
  kKindSystolic: (50, 300),
  kKindDiastolic: (20, 200),
  kKindGlucose: (10, 1000),
  kKindBodyTemp: (25, 45),
  kKindWeight: (20, 400),
  kKindBmi: (10, 80),
  kKindBodyFat: (2, 75),
  kKindLeanMass: (10, 200),
  kKindSpo2: (70, 100),
  kKindRespRate: (4, 40),
  kKindSleep: (1, 1440),
  kKindRhr: (25, 130),
  kKindHrv: (3, 300),
  kKindVo2max: (10, 95),
};

/// PURE: the bridge's VO2max samples as `imported_measurement` rows, dropping
/// our own, the implausible and the unnamed-by-uuid.
@visibleForTesting
List<Map<String, Object?>> vo2maxRowsFrom(List<Object?> samples,
    {String ownId = ''}) {
  final (lo, hi) = kImportedBounds[kKindVo2max]!;
  return [
    for (final e in samples)
      if (e is Map &&
          e['uuid'] is String &&
          (e['uuid'] as String).isNotEmpty &&
          e['ts'] is num &&
          e['value'] is num &&
          (e['value'] as num) >= lo &&
          (e['value'] as num) <= hi &&
          (ownId.isEmpty || e['source'] != ownId))
        {
          'uuid': e['uuid'],
          'ts': (e['ts'] as num).toInt(),
          'kind': kKindVo2max,
          'value': (e['value'] as num).toDouble(),
          'unit': 'ML_PER_KG_PER_MIN',
          'source': (e['source']?.toString().trim().isEmpty ?? true)
              ? 'Unknown app'
              : e['source'].toString(),
        },
  ];
}

/// Turn raw health-store points into `imported_measurement` rows, dropping
/// anything unusable. Pure, so the filtering is testable without a store.
@visibleForTesting
List<Map<String, Object?>> rowsFrom(List<HealthDataPoint> points,
    {String ownId = ''}) {
  final out = <Map<String, Object?>>[];
  final seen = <String>{};
  // Health Connect reports both halves of one blood-pressure reading under the
  // record's single id; HealthKit gives each half its own. The diastolic half
  // of a shared id gets its own key, or it collides with the systolic row.
  final systolicIds = {
    for (final p in points)
      if (p.type == HealthDataType.BLOOD_PRESSURE_SYSTOLIC) p.uuid,
  };
  for (final p in points) {
    final kind = kImportedKinds[p.type];
    if (kind == null) continue;
    // Our own export read back adds nothing and would count a night twice.
    if (ownId.isNotEmpty &&
        (p.sourceId == ownId || p.sourceName == ownId)) {
      continue;
    }
    final double value;
    if (kind == kKindSleep) {
      value = p.dateTo.difference(p.dateFrom).inSeconds / 60;
    } else {
      final v = p.value;
      if (v is! NumericHealthValue) continue;
      final raw = v.numericValue.toDouble();
      value = _kPercentKinds.contains(kind) && raw <= 1 ? raw * 100 : raw;
    }
    final bounds = kImportedBounds[kind];
    if (bounds != null && (value < bounds.$1 || value > bounds.$2)) continue;
    // A record with no uuid cannot be updated or deduplicated later, and the
    // table's whole idempotence rests on it. Skipping is better than minting a
    // synthetic key that re-inserts the same reading on every read.
    if (p.uuid.isEmpty) continue;
    final key = kind == kKindDiastolic && systolicIds.contains(p.uuid)
        ? '${p.uuid}:$kind'
        : p.uuid;
    if (!seen.add(key)) continue;
    out.add({
      'uuid': key,
      'ts': p.dateTo.millisecondsSinceEpoch ~/ 1000,
      'kind': kind,
      'value': value,
      'unit': p.unit.name,
      // MANDATORY. A reading whose source we cannot name is a reading we
      // cannot honestly display, because the entire claim is "we did not
      // measure this — they did".
      'source': p.sourceName.trim().isEmpty ? 'Unknown app' : p.sourceName,
    });
  }
  return out;
}

class ImportedMeasurementImporter {
  ImportedMeasurementImporter({Health? health, bool? isApple})
      : _health = health ?? Health(),
        _isApple = isApple ?? (Platform.isIOS || Platform.isMacOS);

  final Health _health;
  final bool _isApple;

  static const _bridge = MethodChannel('openstrap/health_auth');

  static const List<HealthDataType> _base = [
    HealthDataType.BLOOD_PRESSURE_SYSTOLIC,
    HealthDataType.BLOOD_PRESSURE_DIASTOLIC,
    HealthDataType.BLOOD_GLUCOSE,
    HealthDataType.BODY_TEMPERATURE,
    HealthDataType.WEIGHT,
    HealthDataType.BODY_FAT_PERCENTAGE,
    HealthDataType.LEAN_BODY_MASS,
    HealthDataType.BLOOD_OXYGEN,
    HealthDataType.RESPIRATORY_RATE,
  ];

  static const List<HealthDataType> sleepTypes = [
    HealthDataType.SLEEP_ASLEEP,
    HealthDataType.SLEEP_LIGHT,
    HealthDataType.SLEEP_DEEP,
    HealthDataType.SLEEP_REM,
  ];

  /// Health Connect has no BMI record; HealthKit does. HRV is SDNN on
  /// HealthKit and RMSSD on Health Connect.
  List<HealthDataType> get types => [
        ..._base,
        HealthDataType.RESTING_HEART_RATE,
        if (_isApple) HealthDataType.BODY_MASS_INDEX,
        _isApple
            ? HealthDataType.HEART_RATE_VARIABILITY_SDNN
            : HealthDataType.HEART_RATE_VARIABILITY_RMSSD,
      ];

  List<HealthDataType> get _all => [...types, ...sleepTypes];

  /// READ only. This app writes none of these and never will.
  Future<bool> requestPermission() async {
    try {
      await _health.configure();
      final all = _all;
      final perms = [for (final _ in all) HealthDataAccess.READ];
      if (_isApple) {
        try {
          await _bridge.invokeMethod<bool>('requestVo2maxRead');
        } catch (e) {
          debugPrint('[imported_measurement] vo2max permission: $e');
        }
      }
      final already = await _health.hasPermissions(all, permissions: perms);
      if (already == true) return true;
      return await _health.requestAuthorization(all, permissions: perms);
    } catch (e) {
      debugPrint('[imported_measurement] permission: $e');
      return false;
    }
  }

  /// Read the recent window and store what is there. Returns how many rows
  /// landed; 0 means the store gave back nothing. A read or write that throws
  /// propagates, so the caller reports a failure instead of "nothing to
  /// import" for a store it never managed to read.
  Future<int> sync({DateTime? now}) async {
    final end = now ?? DateTime.now();
    // Health Connect caps third-party reads at 30 days without
    // READ_HEALTH_DATA_HISTORY, which the pinned `health` 11.1.1 cannot
    // request — so ask Android for what it will actually give. A year on Apple
    // is enough for a series that is measured occasionally by hand.
    final start = _isApple
        ? DateTime(end.year - 1, end.month, end.day)
        : end.subtract(const Duration(days: 30));
    await _health.configure();
    var ownId = '';
    try {
      ownId = (await PackageInfo.fromPlatform()).packageName;
    } catch (_) {}
    // Sleep stages are dozens of records a night: two months is plenty for
    // "the nights the band missed", and keeps the table small.
    final sleepStart = end.subtract(const Duration(days: 60));
    var n = await _readWindow(types, start, end, ownId);
    n += await _readWindow(
        sleepTypes, sleepStart.isAfter(start) ? sleepStart : start, end, ownId,
        soft: true);
    if (_isApple) n += await _readVo2max(start, end, ownId);
    return n;
  }

  /// VO2max through the bridge. Soft like the sleep read: a refusal or an
  /// older build without the method must not undo the main read.
  Future<int> _readVo2max(DateTime start, DateTime end, String ownId) async {
    try {
      final raw = await _bridge.invokeMethod<List<Object?>>('vo2maxSamples',
          {'since': start.millisecondsSinceEpoch ~/ 1000});
      final rows = vo2maxRowsFrom(raw ?? const [], ownId: ownId);
      final n = await LocalDb.putImportedMeasurements(rows);
      if (rows.isNotEmpty) {
        await LocalDb.deleteImportedMeasurementsMissing(
          start.millisecondsSinceEpoch ~/ 1000,
          end.millisecondsSinceEpoch ~/ 1000,
          {kKindVo2max},
          {for (final r in rows) r['uuid'] as String},
        );
      }
      return n;
    } catch (e) {
      debugPrint('[imported_measurement] vo2max read: $e');
      return 0;
    }
  }

  Future<int> _readWindow(List<HealthDataType> types, DateTime start,
      DateTime end, String ownId,
      {bool soft = false}) async {
    final List<HealthDataPoint> points;
    try {
      points = await _health.getHealthDataFromTypes(
        types: types,
        startTime: start,
        endTime: end,
      );
    } catch (e) {
      // The main read's failure surfaces to the caller; the sleep read is a
      // second group and must not undo the first.
      if (!soft) rethrow;
      debugPrint('[imported_measurement] sleep read: $e');
      return 0;
    }
    final rows = rowsFrom([
      for (final p in points)
        if (types.contains(p.type)) p
    ], ownId: ownId);
    final n = await LocalDb.putImportedMeasurements(rows);
    // A reading deleted or edited in the health app stops coming back, so the
    // upsert never removes it. Prune only kinds this read actually returned:
    // a HealthKit type the user denied reads back empty, and must not wipe
    // that history.
    // ponytail: deleting the LAST reading of a kind is not pruned (an empty
    // read looks the same as a denied one).
    await LocalDb.deleteImportedMeasurementsMissing(
      start.millisecondsSinceEpoch ~/ 1000,
      end.millisecondsSinceEpoch ~/ 1000,
      {for (final r in rows) r['kind'] as String},
      {for (final r in rows) r['uuid'] as String},
    );
    return n;
  }
}
