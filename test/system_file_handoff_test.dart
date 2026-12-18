import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rafiq/services/system_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('rafiq/system');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'openFile' || call.method == 'shareFile';
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('openFile hands the raw URI to the platform', () async {
    final ok = await SystemService.openFile('content://documents/water.pdf');
    expect(ok, isTrue);
    expect(calls.single.method, 'openFile');
    expect(calls.single.arguments, {'raw': 'content://documents/water.pdf'});
  });

  test('shareFile passes the optional caption only when given', () async {
    await SystemService.shareFile('content://documents/water.pdf');
    expect(calls.single.arguments, {'raw': 'content://documents/water.pdf'});

    calls.clear();
    await SystemService.shareFile('content://documents/water.pdf',
        text: 'water.pdf');
    expect(calls.single.arguments, {
      'raw': 'content://documents/water.pdf',
      'text': 'water.pdf',
    });
  });

  test('a platform failure is a false, not an exception', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'BOOM');
    });
    expect(await SystemService.openFile('content://x'), isFalse);
    expect(await SystemService.shareFile('content://x'), isFalse);
  });
}
