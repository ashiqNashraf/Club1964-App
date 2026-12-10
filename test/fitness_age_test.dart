import 'package:flutter_test/flutter_test.dart';
import 'package:openstrap_edge/compute/fitness_age.dart';

void main() {
  test('a decade mean maps to its midpoint', () {
    expect(fitnessAgeOf(47.2, 'm'), (age: 45, younger: false, older: false));
    expect(fitnessAgeOf(34.4, 'f'), (age: 55, younger: false, older: false));
  });

  test('between two means it interpolates', () {
    // Halfway between 49.1 (35) and 47.2 (45).
    expect(fitnessAgeOf(48.15, 'm')!.age, 40);
  });

  test('never extrapolates past the table', () {
    expect(fitnessAgeOf(60, 'm'), (age: 25, younger: true, older: false));
    expect(fitnessAgeOf(54.4, 'm'), (age: 25, younger: true, older: false));
    expect(fitnessAgeOf(20, 'f'), (age: 75, younger: false, older: true));
  });

  test('abstains without sex or with an impossible VO2max', () {
    expect(fitnessAgeOf(45, null), isNull);
    expect(fitnessAgeOf(45, 'x'), isNull);
    expect(fitnessAgeOf(5, 'm'), isNull);
    expect(fitnessAgeOf(double.nan, 'f'), isNull);
  });

  test('upper-case sex is accepted', () {
    expect(fitnessAgeOf(40, 'F')!.age, 35);
  });
}
