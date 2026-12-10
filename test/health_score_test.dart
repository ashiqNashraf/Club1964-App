// Health score and Healthspan: built only from real readings, and silent when
// there is too little to say anything.
import 'package:flutter_test/flutter_test.dart';
import 'package:openstrap_edge/models/metric.dart';
import 'package:openstrap_edge/ui2/screens/health_screen.dart'
    show healthspanTrends;
import 'package:openstrap_edge/ui2/screens/home_screen.dart' show HomeData;
import 'package:openstrap_edge/ui2/screens/today_cards.dart'
    show healthScoreOf;

void main() {
  test('no score from fewer than three parts', () {
    const d = HomeData(readiness: Metric(value: 80), steps: Metric(value: 5000));
    expect(healthScoreOf(d), isNull);
  });

  test('score is the mean of its parts', () {
    const d = HomeData(
      readiness: Metric(value: 80),
      sleepMin: Metric(value: 420),
      sleepNeedMin: Metric(value: 480),
      steps: Metric(value: 10000),
      stepGoal: 10000,
    );
    final hs = healthScoreOf(d)!;
    expect(hs.parts.map((p) => p.score), [80, 88, 100]);
    expect(hs.score, 89);
  });

  test('healthspan needs a week of points in both windows', () {
    final few = {
      'hrv': [for (var i = 0; i < 10; i++) (t: i * 86400, v: 60.0)],
    };
    expect(healthspanTrends(few), isEmpty);

    final enough = {
      'hrv': [
        for (var i = 0; i < 60; i++) (t: i * 86400, v: i < 30 ? 60.0 : 70.0)
      ],
    };
    final t = healthspanTrends(enough).single;
    expect(t.key, 'hrv');
    expect(t.recent, greaterThan(t.prior));
  });
}
