// fitness_age.dart — Club 1964: the age whose average VO2max matches yours.
//
// Reference: Loe H, Rognmo Ø, Saltin B, Wisløff U. "Aerobic capacity reference
// data in 3816 healthy men and women 20–90 years." PLoS ONE 2013;8(5):e64319,
// Table 2 (HUNT 3 Fitness study, measured treadmill VO2max, mean by decade).
//
// Honest by construction:
//   * it needs a MEASURED or route-estimated VO2max and the user's sex; either
//     missing ⇒ null, never a default;
//   * it interpolates between the decade midpoints and never extrapolates past
//     them: fitter than the 20–29 mean is "25 or younger", below the 70+ mean
//     is "75 or older", because the paper has no data beyond either end;
//   * it is a lookup on a reference table, not a model of the user — the card
//     says which VO2max it used and where it came from.
//
// This replaces nothing upstream removed: upstream's `physiologicalAge` was
// built from resting HR alone (see derivation_engine.dart); this one is built
// from VO2max, which is what the reference table measures.

/// Decade midpoint → mean VO2max (mL·kg⁻¹·min⁻¹), Loe et al. 2013, Table 2.
/// The "+70" group is placed at 75.
const Map<String, List<(double, double)>> kHuntVo2maxMean = {
  'm': [(25, 54.4), (35, 49.1), (45, 47.2), (55, 42.6), (65, 39.2), (75, 35.3)],
  'f': [(25, 43.0), (35, 40.0), (45, 38.4), (55, 34.4), (65, 31.1), (75, 28.3)],
};

/// A fitness age. [age] is whole years. [younger] means "at most [age]" (the
/// VO2max is at or above the youngest group's mean); [older] means "at least
/// [age]".
typedef FitnessAge = ({int age, bool younger, bool older});

/// PURE. Null when [sex] is not 'm' or 'f', or [vo2max] is not a plausible
/// human value (10–95 mL·kg⁻¹·min⁻¹).
FitnessAge? fitnessAgeOf(double vo2max, String? sex) {
  final t = kHuntVo2maxMean[sex?.toLowerCase()];
  if (t == null || !vo2max.isFinite || vo2max < 10 || vo2max > 95) return null;
  if (vo2max >= t.first.$2) {
    return (age: t.first.$1.round(), younger: true, older: false);
  }
  if (vo2max <= t.last.$2) {
    return (age: t.last.$1.round(), younger: false, older: true);
  }
  for (var i = 0; i < t.length - 1; i++) {
    final (a0, v0) = t[i];
    final (a1, v1) = t[i + 1];
    if (vo2max <= v0 && vo2max >= v1) {
      final age = a0 + (v0 - vo2max) / (v0 - v1) * (a1 - a0);
      return (age: age.round(), younger: false, older: false);
    }
  }
  return null; // unreachable: the table is strictly decreasing
}
