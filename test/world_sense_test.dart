import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/services/world_sense.dart';

void main() {
  late DateTime now;
  late SenseInterpreter s;
  setUp(() {
    now = DateTime(2026, 10, 7, 12);
    s = SenseInterpreter(clock: () => now);
  });

  List<SenseKind> feed(Map<String, Object> e, {int ms = 50}) {
    now = now.add(Duration(milliseconds: ms));
    return s.feed(e).map((e) => e.kind).toList();
  }

  Map<String, Object> accel(double x, double y, double z) =>
      {'type': 'accel', 'x': x, 'y': y, 'z': z};

  test('three hard jolts in under a second are a shake, then a cooldown', () {
    final kinds = <SenseKind>[];
    for (var i = 0; i < 3; i++) {
      kinds.addAll(feed(accel(25, 9.8, 0), ms: 150));
      kinds.addAll(feed(accel(0, 9.8, 0), ms: 50));
    }
    expect(kinds.where((k) => k == SenseKind.shake).length, 1);
    final again = <SenseKind>[];
    for (var i = 0; i < 3; i++) {
      again.addAll(feed(accel(25, 9.8, 0), ms: 150));
    }
    expect(again, isNot(contains(SenseKind.shake)), reason: 'cooldown');
  });

  test('holding the phone tilted sends one tilt event toward the low side', () {
    final events = <SenseEvent>[];
    for (var i = 0; i < 40; i++) {
      now = now.add(const Duration(milliseconds: 50));
      events.addAll(s.feed(accel(7, 6.5, 0)));
    }
    final tilts = events.where((e) => e.kind == SenseKind.tilt).toList();
    expect(tilts.length, 1);
    expect(tilts.single.value, -1, reason: 'x>0 means the right side is up');
  });

  test('darkness must last a few seconds, light brings it back', () {
    expect(feed({'type': 'light', 'lux': 1.0}, ms: 1000), isEmpty);
    expect(feed({'type': 'light', 'lux': 1.0}, ms: 3000), isEmpty);
    expect(feed({'type': 'light', 'lux': 1.0}, ms: 3000), [SenseKind.dark]);
    expect(feed({'type': 'light', 'lux': 200.0}, ms: 1000), [SenseKind.light]);
  });

  test('charger, low battery once, music', () {
    expect(feed({'type': 'battery', 'level': 50, 'charging': false}), isEmpty);
    expect(feed({'type': 'battery', 'level': 50, 'charging': true}),
        [SenseKind.charging]);
    expect(feed({'type': 'battery', 'level': 12, 'charging': false}),
        [SenseKind.unplugged, SenseKind.batteryLow]);
    expect(feed({'type': 'battery', 'level': 11, 'charging': false}), isEmpty);
    expect(feed({'type': 'headphones', 'on': true, 'music': true}),
        [SenseKind.music]);
    expect(feed({'type': 'headphones', 'on': false, 'music': false}),
        [SenseKind.musicStopped]);
  });
}
