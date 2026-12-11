// Club 1964: a fresh install (or one restored from a backup that turns
// export on) was never asked by iOS for write access, and the Connect card
// hid as soon as export was on, so sleep never reached Apple Health.

import 'package:flutter_test/flutter_test.dart';

import 'package:openstrap_edge/health/health_permission_status.dart';

void main() {
  const a = HealthWriteAuth.authorized;
  const n = HealthWriteAuth.notDetermined;
  const d = HealthWriteAuth.denied;

  HealthWriteNeed need(bool enabled, Map<String, HealthWriteAuth> perms,
          {bool apple = true}) =>
      healthWriteNeed(enabled: enabled, apple: apple, perms: perms);

  test('export off: offer Connect', () {
    expect(need(false, const {}), HealthWriteNeed.connect);
  });

  test('export on but this install was never asked: still offer Connect', () {
    expect(need(true, const {'sleep': n, 'heart_rate': n}),
        HealthWriteNeed.connect);
    expect(need(true, const {'sleep': a, 'weight': n}),
        HealthWriteNeed.connect);
  });

  test('sleep refused: say where to turn it on', () {
    expect(need(true, const {'sleep': d, 'heart_rate': a}),
        HealthWriteNeed.sleepDenied);
  });

  test('all granted, or nothing readable: nothing to offer', () {
    expect(need(true, const {'sleep': a, 'heart_rate': a}),
        HealthWriteNeed.none);
    expect(need(true, const {}), HealthWriteNeed.none);
    expect(need(true, const {'sleep': HealthWriteAuth.unknown}),
        HealthWriteNeed.none);
  });

  test('Health Connect: the per-type read is unreliable, so only the switch',
      () {
    expect(need(true, const {'sleep': n}, apple: false), HealthWriteNeed.none);
    expect(need(false, const {}, apple: false), HealthWriteNeed.connect);
  });
}
