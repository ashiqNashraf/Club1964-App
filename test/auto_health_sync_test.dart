import 'package:flutter_test/flutter_test.dart';
import 'package:openstrap_edge/health/auto_health_sync.dart';

void main() {
  final now = DateTime(2026, 12, 9, 12);

  test('off never reads', () {
    expect(
        shouldAutoHealthSync(enabled: false, lastAttempt: null, now: now),
        isFalse);
  });

  test('first pass reads straight away', () {
    expect(shouldAutoHealthSync(enabled: true, lastAttempt: null, now: now),
        isTrue);
  });

  test('inside the interval is held off, after it reads again', () {
    expect(
        shouldAutoHealthSync(
            enabled: true,
            lastAttempt: now.subtract(const Duration(hours: 2)),
            now: now),
        isFalse);
    expect(
        shouldAutoHealthSync(
            enabled: true,
            lastAttempt: now.subtract(const Duration(hours: 7)),
            now: now),
        isTrue);
  });
}
