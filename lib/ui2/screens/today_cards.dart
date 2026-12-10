// The Today cards in the WHOOP / Hume / Apple Watch mould, built only from
// what HomeData carries:
//
// * HealthMonitorCard — last night's vitals, each with a dot that says whether
//   it sits inside this person's usual range (the same z the rings use). No
//   baseline yet ⇒ a grey dot and "learning", never a guessed verdict.
// * ActivityRingsCard — three concentric rings: steps against the step goal,
//   strain against today's target, and active energy against a move goal.
//   A ring with no reading is not drawn.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/decimal_text.dart' show displayFixed;
import '../ui2.dart';
import 'day_timeline.dart' show Moment;
import 'health_screen.dart' show skinTempText;
import 'home_screen.dart' show HomeData, thousands, unitsOf;
import 'wellness_screen.dart' show stressLevelLabel;

/// A metric's icon on a soft disc of its own colour: the leading mark every
/// row on the Today cards carries.
Widget metricDisc(BuildContext c, IconData icon, Color hue, {double size = 30}) {
  final p = P.of(c);
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: p.wash(hue), shape: BoxShape.circle),
    child: Icon(icon, size: size * .52, color: p.on(hue)),
  );
}

/// Inside the usual range, a little out, well out, or not known yet.
enum VitalStatus { usual, watch, out, learning }

VitalStatus vitalStatusOf(double? z) {
  if (z == null) return VitalStatus.learning;
  final a = z.abs();
  if (a <= 1) return VitalStatus.usual;
  if (a <= 2) return VitalStatus.watch;
  return VitalStatus.out;
}

Color vitalHue(VitalStatus s) => switch (s) {
      VitalStatus.usual => C.green,
      VitalStatus.watch => C.gold,
      VitalStatus.out => C.red,
      VitalStatus.learning => C.n500,
    };

class HealthMonitorCard extends StatelessWidget {
  final HomeData d;
  final VoidCallback? onTap;
  const HealthMonitorCard(this.d, {super.key, this.onTap});

  @override
  Widget build(BuildContext c) {
    final p = P.of(c);
    final l = AppLocalizations.of(c);
    final rows = <(String, String, VitalStatus, IconData, Color)>[];

    void add(String label, double? v, String text, Object? block, IconData icon,
        Color hue) {
      if (v == null) return;
      rows.add((label, text, vitalStatusOf(usualZ(v, block)), icon, hue));
    }

    add(l?.homeRingRestingHr ?? 'Resting HR', d.rhr.value?.toDouble(),
        '${d.rhr.value?.round()} bpm', d.baselines?['resting_hr'],
        LucideIcons.heart, C.red);
    add(l?.healthRowHrv ?? 'HRV', d.hrv.value?.toDouble(),
        '${d.hrv.value?.round()} ms', d.baselines?['hrv'],
        LucideIcons.activity, C.green);
    add(l?.healthRowRespRate ?? 'Respiratory rate', d.resp.value?.toDouble(),
        '${displayFixed(d.resp.value ?? 0, 1)} br/min',
        d.baselines?['resp_rate'], LucideIcons.wind, C.teal);
    if (d.spo2.value case final v?) {
      add(l?.wearableRowSpo2 ?? 'Blood oxygen', v.toDouble(), '${v.round()}%',
          d.baselines?['spo2'], LucideIcons.droplet, C.blue);
    }
    final skin = skinTempText(d.skinTemp, units: unitsOf(c), l: l);
    if (skin != null) {
      final z = (d.skinTemp?['value'] as num?)?.toDouble();
      rows.add((
        l?.healthRowSkinTemp ?? 'Skin temperature',
        '${skin.value} ${skin.unit}'.trim(),
        vitalStatusOf(z),
        LucideIcons.thermometer,
        C.orange,
      ));
    }
    if (rows.isEmpty) return const SizedBox.shrink();

    final flagged = rows.where((r) =>
        r.$3 == VitalStatus.watch || r.$3 == VitalStatus.out).length;
    final allLearning = rows.every((r) => r.$3 == VitalStatus.learning);
    final verdict = allLearning
        ? (l?.homeMonitorLearning ?? 'Learning your usual')
        : flagged == 0
            ? (l?.homeMonitorAllUsual ?? 'All in your usual range')
            : (l?.homeMonitorSomeOut(flagged) ??
                '$flagged outside your usual range');
    final verdictHue = allLearning
        ? C.n500
        : flagged == 0
            ? C.green
            : C.gold;

    return Surface(
      key: const ValueKey('home-health-monitor'),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text(l?.homeHealthMonitor ?? 'Health monitor',
                style: F.head.copyWith(color: p.ink)),
          ),
          const SizedBox(width: S.x2),
          Flexible(
            child: Text(verdict,
                textAlign: TextAlign.end,
                style: F.cap.copyWith(
                    color: p.on(verdictHue), fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: S.x2),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(color: p.line, height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: S.x2),
            child: Row(children: [
              metricDisc(c, rows[i].$4, rows[i].$5),
              const SizedBox(width: S.x3),
              Expanded(
                child: Text(rows[i].$1,
                    style: F.body.copyWith(color: p.ink2)),
              ),
              const SizedBox(width: S.x2),
              Flexible(
                child: Text(rows[i].$2,
                    textAlign: TextAlign.end,
                    style: F.body.copyWith(
                        color: p.ink, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: S.x2),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                    color: p.on(vitalHue(rows[i].$3)),
                    shape: BoxShape.circle),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}

/// The ring goals. Targets the user is aiming at, not measurements: Apple's
/// defaults for Exercise and Stand, and a moderate Move goal.
const kMoveGoalKcal = 500;
const kExerciseGoalMin = 30;
const kStandGoalHours = 12;

/// Move / Exercise / Stand, Apple Watch's three rings, from what the band
/// measured: active energy, movement minutes, and hours with stepping in them.
/// Steps sit under the rings as a line of their own. A ring with no reading is
/// not drawn.
class ActivityRingsCard extends StatelessWidget {
  final HomeData d;
  const ActivityRingsCard(this.d, {super.key});

  @override
  Widget build(BuildContext c) {
    final p = P.of(c);
    final l = AppLocalizations.of(c);
    final rings = <(double, Color, IconData, String)>[];

    final kcal = d.calories.value;
    if (kcal != null) {
      rings.add((
        kcal / kMoveGoalKcal,
        C.red,
        LucideIcons.flame,
        l?.homeRingsMove(thousands(kcal), thousands(kMoveGoalKcal)) ??
            'Move ${thousands(kcal)} / ${thousands(kMoveGoalKcal)} kcal goal',
      ));
    }
    final ex = d.activeMin.value;
    if (ex != null) {
      rings.add((
        ex / kExerciseGoalMin,
        C.green,
        LucideIcons.dumbbell,
        l?.homeRingsExercise('${ex.round()}', '$kExerciseGoalMin') ??
            'Exercise ${ex.round()} / $kExerciseGoalMin min',
      ));
    }
    final stand = d.standHours;
    if (stand != null) {
      rings.add((
        stand / kStandGoalHours,
        C.teal,
        LucideIcons.personStanding,
        l?.homeRingsStand('$stand', '$kStandGoalHours') ??
            'Stand $stand / $kStandGoalHours h',
      ));
    }
    final steps = d.steps.value;
    if (rings.isEmpty && steps == null) return const SizedBox.shrink();

    const size = 84.0;
    return Surface(
      key: const ValueKey('home-activity-rings'),
      child: Row(children: [
        if (rings.isNotEmpty) ...[
          SizedBox(
            width: size,
            height: size,
            child: Stack(children: [
              for (var i = 0; i < rings.length; i++)
                Positioned.fill(
                  child: Padding(
                    padding: EdgeInsets.all(i * 13.0),
                    child: CustomPaint(
                      painter: Ring(rings[i].$1.clamp(0.0, 1.0), rings[i].$2,
                          p.track,
                          stroke: 10, solid: true),
                    ),
                  ),
                ),
            ]),
          ),
          const SizedBox(width: S.x4),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l?.homeActivityRings ?? 'Activity',
                  style: F.head.copyWith(color: p.ink)),
              const SizedBox(height: S.x1),
              for (final r in rings) _legend(c, r.$3, r.$2, r.$4),
              if (steps != null && d.stepGoal > 0)
                _legend(
                    c,
                    LucideIcons.footprints,
                    C.blue,
                    l?.homeRingsSteps(thousands(steps), thousands(d.stepGoal)) ??
                        'Steps ${thousands(steps)} / ${thousands(d.stepGoal)}'),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _legend(BuildContext c, IconData icon, Color hue, String text) {
    final p = P.of(c);
    return Padding(
      padding: const EdgeInsets.only(top: S.x1),
      child: Row(children: [
        Icon(icon, size: 15, color: p.on(hue)),
        const SizedBox(width: S.x2),
        Flexible(child: Text(text, style: F.cap.copyWith(color: p.ink2))),
      ]),
    );
  }
}

/// One part of the health score: its name, icon, colour and 0-100 position.
typedef ScorePart = ({String name, IconData icon, Color hue, int score});

/// The health score: the mean of up to five parts, each a 0-100 position read
/// off a real measurement. Recovery is already 0-100; sleep is time asleep
/// against the computed need; resting HR and HRV are their distance from this
/// person's own usual (at the usual = 75, one spread better or worse = ±20);
/// activity is steps against the goal. Fewer than three parts ⇒ no score.
({int score, List<ScorePart> parts})? healthScoreOf(HomeData d,
    [AppLocalizations? l]) {
  int clamp(num v) => v.round().clamp(0, 100);
  final parts = <ScorePart>[];
  if (d.readiness.value case final r?) {
    parts.add((
      name: l?.homeRingRecovery ?? 'Recovery',
      icon: LucideIcons.batteryCharging,
      hue: C.green,
      score: clamp(r)
    ));
  }
  final need = d.sleepNeedMin.value;
  if (d.sleepMin.value case final m? when need != null && need > 0) {
    parts.add((
      name: l?.homeRingSleep ?? 'Sleep',
      icon: LucideIcons.moon,
      hue: C.indigo,
      score: clamp(m / need * 100)
    ));
  }
  if (usualZ(d.rhr.value, d.baselines?['resting_hr']) case final z?) {
    parts.add((
      name: l?.homeRingRestingHr ?? 'Resting HR',
      icon: LucideIcons.heart,
      hue: C.red,
      score: clamp(75 - 20 * z)
    ));
  }
  if (usualZ(d.hrv.value, d.baselines?['hrv']) case final z?) {
    parts.add((
      name: l?.healthRowHrv ?? 'HRV',
      icon: LucideIcons.activity,
      hue: C.purple,
      score: clamp(75 + 20 * z)
    ));
  }
  if (d.steps.value case final s? when d.stepGoal > 0) {
    parts.add((
      name: l?.homeActivityRings ?? 'Activity',
      icon: LucideIcons.footprints,
      hue: C.blue,
      score: clamp(s / d.stepGoal * 100)
    ));
  }
  if (parts.length < 3) return null;
  final mean = parts.map((e) => e.score).reduce((a, b) => a + b) / parts.length;
  return (score: mean.round(), parts: parts);
}

Color scoreHue(int score) => score >= 67
    ? C.green
    : score >= 34
        ? C.gold
        : C.red;

class HealthScoreCard extends StatelessWidget {
  final HomeData d;
  const HealthScoreCard(this.d, {super.key});

  @override
  Widget build(BuildContext c) {
    final p = P.of(c);
    final l = AppLocalizations.of(c);
    final hs = healthScoreOf(d, l);
    if (hs == null) return const SizedBox.shrink();
    return scoreSurface(
        c,
        const ValueKey('home-health-score'),
        hs,
        l?.homeHealthScore ?? 'Health score',
        l?.homeHealthScoreSub ?? 'Recovery, sleep, heart and activity together');
  }
}

/// A 0–100 score as a ring, with every part that made it listed under it.
/// Shared by the Health score on Today and the Sleep score.
Widget scoreSurface(BuildContext c, Key key,
    ({int score, List<ScorePart> parts}) hs, String title, String sub) {
    final p = P.of(c);
    final hue = scoreHue(hs.score);
    return Surface(
      key: key,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SizedBox(
            width: 64,
            height: 64,
            child: Stack(alignment: Alignment.center, children: [
              Positioned.fill(
                child: CustomPaint(
                    painter: Ring(hs.score / 100, hue, p.track,
                        stroke: 7, solid: true)),
              ),
              Text('${hs.score}',
                  style: F.head.copyWith(
                      color: p.ink, fontWeight: FontWeight.w700)),
            ]),
          ),
          const SizedBox(width: S.x4),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: F.head.copyWith(color: p.ink)),
                  const SizedBox(height: 2),
                  Text(sub, style: F.cap.copyWith(color: p.ink3)),
                ]),
          ),
        ]),
        const SizedBox(height: S.x3),
        for (final part in hs.parts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: S.x1),
            child: Row(children: [
              metricDisc(c, part.icon, part.hue, size: 26),
              const SizedBox(width: S.x3),
              Expanded(
                  child: Text(part.name,
                      style: F.body.copyWith(color: p.ink2))),
              SizedBox(
                width: 90,
                child: ClipRRect(
                  borderRadius: R.rPill,
                  child: LinearProgressIndicator(
                    value: part.score / 100,
                    minHeight: 6,
                    color: p.on(part.hue),
                    backgroundColor: p.track,
                  ),
                ),
              ),
              const SizedBox(width: S.x2),
              SizedBox(
                width: 30,
                child: Text('${part.score}',
                    textAlign: TextAlign.end,
                    style: F.body.copyWith(
                        color: p.ink, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
      ]),
    );
}

/// Last night's stress, with a door to a minute of slow breathing.
class StressCard extends StatelessWidget {
  final HomeData d;
  final VoidCallback? onBreathe;
  const StressCard(this.d, {super.key, this.onBreathe});

  @override
  Widget build(BuildContext c) {
    final p = P.of(c);
    final l = AppLocalizations.of(c);
    final v = d.stress.value;
    if (v == null) return const SizedBox.shrink();
    final hue = v < 34
        ? C.green
        : v < 67
            ? C.gold
            : C.red;
    final level = d.stressLevel == null
        ? null
        : stressLevelLabel(l, d.stressLevel!);
    return Surface(
      key: const ValueKey('home-stress'),
      onTap: onBreathe,
      child: Row(children: [
        metricDisc(c, LucideIcons.brain, C.purple, size: 40),
        const SizedBox(width: S.x3),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l?.healthRowStress ?? 'Stress',
                style: F.head.copyWith(color: p.ink)),
            const SizedBox(height: 2),
            Text(
                [
                  ?level,
                  l?.homeBreatheTitle ?? 'Breathe',
                ].join(' · '),
                style: F.cap.copyWith(color: p.ink3)),
            const SizedBox(height: S.x2),
            ClipRRect(
              borderRadius: R.rPill,
              child: LinearProgressIndicator(
                value: (v / 100).clamp(0.0, 1.0),
                minHeight: 6,
                color: p.on(hue),
                backgroundColor: p.track,
              ),
            ),
          ]),
        ),
        const SizedBox(width: S.x3),
        Text('${v.round()}',
            style: F.t2.copyWith(
                color: p.on(hue), fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// Today's sleep, naps and sessions, each with its own icon and colour.
class TodayActivitiesCard extends StatelessWidget {
  final List<Moment> items;
  final VoidCallback? onTap;
  const TodayActivitiesCard(this.items, {super.key, this.onTap});

  @override
  Widget build(BuildContext c) {
    final p = P.of(c);
    final l = AppLocalizations.of(c);
    if (items.isEmpty) return const SizedBox.shrink();
    return Surface(
      key: const ValueKey('home-activities'),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l?.homeActivitiesToday ?? "Today's activities",
            style: F.head.copyWith(color: p.ink)),
        const SizedBox(height: S.x2),
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) Divider(color: p.line, height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: S.x2),
            child: Row(children: [
              metricDisc(c, items[i].icon, items[i].color ?? C.blue),
              const SizedBox(width: S.x3),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(items[i].title,
                          style: F.body.copyWith(
                              color: p.ink, fontWeight: FontWeight.w600)),
                      if (items[i].detail.isNotEmpty)
                        Text(items[i].detail,
                            style: F.cap.copyWith(color: p.ink3)),
                    ]),
              ),
            ]),
          ),
        ],
      ]),
    );
  }
}
