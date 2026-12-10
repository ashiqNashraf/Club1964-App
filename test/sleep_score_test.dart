// The Club 1964 sleep score: every part is a number the Sleep screen already
// shows, and it abstains below two parts rather than guessing.
import 'package:flutter_test/flutter_test.dart';
import 'package:openstrap_edge/models/metric.dart';
import 'package:openstrap_edge/ui2/screens/sleep_detail.dart';

void main() {
  test('duration vs need and efficiency average into the score', () {
    final s = sleepScoreOf(const SleepData(
      night: {'duration_min': 420, 'efficiency': .9},
      need: Metric(value: 480, unit: 'min', confidence: .8),
    ));
    expect(s, isNotNull);
    expect(s!.parts.map((p) => p.score), [88, 90]);
    expect(s.score, 89);
  });

  test('more sleep than needed caps at 100', () {
    final s = sleepScoreOf(const SleepData(
      night: {'duration_min': 600, 'efficiency': 1.0},
      need: Metric(value: 480, unit: 'min', confidence: .8),
    ));
    expect(s!.score, 100);
  });

  test('bedtime on your usual minute scores 100 for timing', () {
    final onset = DateTime(2026, 12, 9, 23, 0).millisecondsSinceEpoch ~/ 1000;
    final usual = [
      for (var d = 1; d <= 4; d++)
        DateTime(2026, 12, 9 - d, 23, 0).millisecondsSinceEpoch ~/ 1000,
    ];
    final s = sleepScoreOf(SleepData(
      night: {'efficiency': .8, 'onset_ts': onset},
      onsetHistory: usual,
    ));
    expect(s!.parts.last.score, 100);
    expect(s.score, 90);
  });

  test('one part alone is not a score', () {
    expect(
        sleepScoreOf(const SleepData(night: {'efficiency': .9})), isNull);
    expect(sleepScoreOf(const SleepData()), isNull);
  });
}
