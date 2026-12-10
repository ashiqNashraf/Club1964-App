// The on-phone analysis of what Apple Health / Health Connect already held.
import 'package:flutter_test/flutter_test.dart';
import 'package:openstrap_edge/health/health_measurement_import.dart';
import 'package:openstrap_edge/health/health_store_view.dart';

void main() {
  const day = 86400;
  final now = DateTime(2026, 12, 10, 12).millisecondsSinceEpoch ~/ 1000;

  test('averages, range and the last 30 days against the 30 before', () {
    final rows = [
      for (var i = 0; i < 10; i++)
        {'ts': now - i * day, 'value': 50, 'source': 'Watch'},
      for (var i = 31; i < 41; i++)
        {'ts': now - i * day, 'value': 60, 'source': 'Watch'},
    ];
    final t = storeTrendOf(kKindRhr, rows, nowTs: now)!;
    expect(t.n, 20);
    expect(t.mean, 55);
    expect(t.min, 50);
    expect(t.max, 60);
    expect(t.recent, 50);
    expect(t.prior, 60);
    expect(t.sources, {'Watch'});
  });

  test('too little history is no trend', () {
    final rows = [
      for (var i = 0; i < 3; i++) {'ts': now - i * day, 'value': 50}
    ];
    expect(storeTrendOf(kKindRhr, rows, nowTs: now), isNull);
  });

  test('sleep pieces add up per night, and only the longest source counts',
      () {
    final rows = [
      for (var i = 0; i < 8; i++) ...[
        {'ts': now - i * day, 'value': 200, 'source': 'Watch'},
        {'ts': now - i * day + 60, 'value': 220, 'source': 'Watch'},
        {'ts': now - i * day + 120, 'value': 300, 'source': 'Phone'},
      ],
    ];
    final t = storeTrendOf(kKindSleep, rows, nowTs: now)!;
    expect(t.n, 8);
    expect(t.mean, 420);
    expect(t.sources, {'Watch'});
  });
}
