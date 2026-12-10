import 'package:flutter_test/flutter_test.dart';
import 'package:openstrap_edge/sync/file_log.dart';

void main() {
  test('link lines are recognised, other lines are not', () {
    expect(linkEventOf('Connected + subscribed — listening (history + live).'),
        LinkEvent.connected);
    expect(linkEventOf('Link down (reason=timeout).'), LinkEvent.dropped);
    expect(linkEventOf('No data for >120s — bouncing the link.'),
        LinkEvent.silent);
    expect(linkEventOf('Connection dropped — reconnecting…'),
        LinkEvent.reconnecting);
    expect(linkEventOf('[ai] sweep scan skipped'), isNull);
  });

  test('a stored event line round-trips', () {
    final e = FileLog.parseEvent('2026-12-10T08:00:00.000\tLink down (x).')!;
    expect(e.$1, DateTime(2026, 12, 10, 8));
    expect(e.$2, 'Link down (x).');
    expect(FileLog.parseEvent('no tab here'), isNull);
  });
}
