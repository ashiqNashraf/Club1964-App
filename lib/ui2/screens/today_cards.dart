// Two Today cards in the WHOOP / Apple Watch mould, built only from what
// HomeData already carries:
//
// * HealthMonitorCard — last night's vitals, each with a dot that says whether
//   it sits inside this person's usual range (the same z the rings use). No
//   baseline yet ⇒ a grey dot and "learning", never a guessed verdict.
// * ActivityRingsCard — three concentric rings: steps against the step goal,
//   strain against today's target, and active energy against a move goal.
//   A ring with no reading is not drawn.
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/decimal_text.dart' show displayFixed;
import '../ui2.dart';
import 'health_screen.dart' show skinTempText;
import 'home_screen.dart' show HomeData, thousands, unitsOf;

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
    final rows = <(String, String, VitalStatus)>[];

    void add(String label, double? v, String text, Object? block) {
      if (v == null) return;
      rows.add((label, text, vitalStatusOf(usualZ(v, block))));
    }

    add(l?.homeRingRestingHr ?? 'Resting HR', d.rhr.value?.toDouble(),
        '${d.rhr.value?.round()} bpm', d.baselines?['resting_hr']);
    add(l?.healthRowHrv ?? 'HRV', d.hrv.value?.toDouble(),
        '${d.hrv.value?.round()} ms', d.baselines?['hrv']);
    add(l?.healthRowRespRate ?? 'Respiratory rate', d.resp.value?.toDouble(),
        '${displayFixed(d.resp.value ?? 0, 1)} br/min',
        d.baselines?['resp_rate']);
    if (d.spo2.value case final v?) {
      add(l?.wearableRowSpo2 ?? 'Blood oxygen', v.toDouble(), '${v.round()}%',
          d.baselines?['spo2']);
    }
    final skin = skinTempText(d.skinTemp, units: unitsOf(c), l: l);
    if (skin != null) {
      final z = (d.skinTemp?['value'] as num?)?.toDouble();
      rows.add((
        l?.healthRowSkinTemp ?? 'Skin temperature',
        '${skin.value} ${skin.unit}'.trim(),
        vitalStatusOf(z),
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

/// The move goal for the active-energy ring. A target the user is aiming at,
/// not a measurement; stated on the card as "goal".
const kMoveGoalKcal = 500;

class ActivityRingsCard extends StatelessWidget {
  final HomeData d;
  const ActivityRingsCard(this.d, {super.key});

  @override
  Widget build(BuildContext c) {
    final p = P.of(c);
    final l = AppLocalizations.of(c);
    final rings = <(double, Color, String)>[];

    final steps = d.steps.value;
    if (steps != null && d.stepGoal > 0) {
      rings.add((
        steps / d.stepGoal,
        C.green,
        l?.homeRingsSteps(thousands(steps), thousands(d.stepGoal)) ??
            'Steps ${thousands(steps)} / ${thousands(d.stepGoal)}',
      ));
    }
    final strain = d.strain.value;
    final high = (d.strainTarget?['high'] as num?)?.toDouble();
    if (strain != null && high != null && high > 0) {
      rings.add((
        strain / high,
        C.blue,
        l?.homeRingsStrain(displayFixed(strain, 1), displayFixed(high, 1)) ??
            'Strain ${displayFixed(strain, 1)} / ${displayFixed(high, 1)}',
      ));
    }
    final kcal = d.calories.value;
    if (kcal != null) {
      rings.add((
        kcal / kMoveGoalKcal,
        C.pink,
        l?.homeRingsMove(thousands(kcal), thousands(kMoveGoalKcal)) ??
            'Move ${thousands(kcal)} / ${thousands(kMoveGoalKcal)} kcal goal',
      ));
    }
    if (rings.isEmpty) return const SizedBox.shrink();

    const size = 72.0;
    return Surface(
      key: const ValueKey('home-activity-rings'),
      child: Row(children: [
        SizedBox(
          width: size,
          height: size,
          child: Stack(children: [
            for (var i = 0; i < rings.length; i++)
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.all(i * 11.0),
                  child: CustomPaint(
                    painter: Ring(rings[i].$1.clamp(0.0, 1.0), rings[i].$2,
                        p.track,
                        stroke: 8, solid: true),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(width: S.x4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l?.homeActivityRings ?? 'Activity',
                  style: F.head.copyWith(color: p.ink)),
              const SizedBox(height: S.x1),
              for (final r in rings)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Row(children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                          color: p.on(r.$2), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: S.x2),
                    Flexible(
                      child: Text(r.$3,
                          style: F.cap.copyWith(color: p.ink2)),
                    ),
                  ]),
                ),
            ],
          ),
        ),
      ]),
    );
  }
}
