import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/wellbeing/screen_session.dart';

void main() {
  test('nudges after 40 minutes of use, then every 30, resets on a break', () {
    final s = ScreenSession();
    var now = DateTime(2026, 10, 7, 10);
    final nudges = <int>[];
    for (var m = 0; m <= 100; m++) {
      if (s.tick(now)) nudges.add(m);
      now = now.add(const Duration(minutes: 1));
    }
    expect(nudges, [40, 70, 100]);

    // Ten minutes with the screen off: a fresh start.
    now = now.add(const Duration(minutes: 10));
    expect(s.tick(now), isFalse);
    expect(s.minutesAt(now), 0);
  });
}
