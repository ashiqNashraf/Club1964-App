import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openstrap_edge/health/health_permission_status.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const ch = MethodChannel('test/health_auth_probe');

  void reply(Object? r) => TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger
      .setMockMethodCallHandler(ch, (call) async {
    expect(call.method, 'probe');
    return r;
  });

  test('a missing HealthKit entitlement is told apart', () async {
    reply({
      'available': true,
      'ok': false,
      'code': 4,
      'message': 'Missing com.apple.developer.healthkit entitlement.',
    });
    final r = await appleHealthRefusal(channel: ch);
    expect(r?.entitlement, isTrue);
    expect(r?.detail, contains('entitlement'));
  });

  test('another HealthKit error is not called an entitlement', () async {
    reply({'available': true, 'ok': false, 'code': 5, 'message': 'Denied'});
    expect((await appleHealthRefusal(channel: ch))?.entitlement, isFalse);
  });

  test('no error, no store or no channel: null', () async {
    reply({'available': true, 'ok': true, 'code': 0, 'message': ''});
    expect(await appleHealthRefusal(channel: ch), isNull);
    reply({'available': false});
    expect(await appleHealthRefusal(channel: ch), isNull);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ch, null);
    expect(await appleHealthRefusal(channel: ch), isNull);
  });
}
