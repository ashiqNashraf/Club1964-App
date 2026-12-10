// The newest night from the phone's health store: one source, never summed
// across sources.
import 'package:flutter_test/flutter_test.dart';
import 'package:openstrap_edge/health/health_store_view.dart';

int _ts(int day, int hour) =>
    DateTime(2026, 8, day, hour).millisecondsSinceEpoch ~/ 1000;

void main() {
  test('no rows, no night', () => expect(newestNight(const []), isNull));

  test('newest night, from the source that logged the most', () {
    final n = newestNight([
      {'ts': _ts(16, 4), 'value': 200, 'source': 'Apple Watch'},
      {'ts': _ts(16, 6), 'value': 250, 'source': 'Apple Watch'},
      {'ts': _ts(16, 6), 'value': 420, 'source': 'iPhone'},
      {'ts': _ts(15, 6), 'value': 480, 'source': 'Apple Watch'},
    ])!;
    expect(n.day, '2026-08-16');
    expect(n.source, 'Apple Watch');
    expect(n.min, 450);
  });
}
