import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/pet_2d/window_rain.dart';

/// `WD-06`: rain on the window.
///
/// Manual only — the app never guesses the weather — and stateless: every drop
/// is derived from its index and the seconds fed in, so the same second always
/// paints the same glass. That is what makes it testable at all.
void main() {
  const win = Rect.fromLTWH(100, 40, 200, 160);

  group('the rain moves', () {
    test('drops fall as time passes', () {
      const early = WindowRain(seconds: 0);
      const later = WindowRain(seconds: 3);
      // Not every drop has moved the same amount, but the set as a whole has.
      var moved = 0;
      for (var i = 0; i < WindowRain.dropCount; i++) {
        if ((early.positionOf(i).dy - later.positionOf(i).dy).abs() > 0.001) {
          moved++;
        }
      }
      expect(moved, greaterThan(WindowRain.dropCount ~/ 2));
    });

    test('the same second always paints the same glass', () {
      // No random source anywhere: the rain is a function of time.
      const a = WindowRain(seconds: 7.25);
      const b = WindowRain(seconds: 7.25);
      for (var i = 0; i < WindowRain.dropCount; i++) {
        expect(a.positionOf(i), b.positionOf(i));
      }
    });

    test('drops are spread across the glass, not stacked in one lane', () {
      const rain = WindowRain(seconds: 2);
      final lanes = <double>{
        for (var i = 0; i < WindowRain.dropCount; i++)
          (rain.positionOf(i).dx * 10).roundToDouble(),
      };
      expect(lanes.length, greaterThan(6), reason: 'one lane is a leak');
    });

    test('every drop stays inside the window', () {
      for (var t = 0.0; t < 30; t += 1.5) {
        final rain = WindowRain(seconds: t);
        for (var i = 0; i < WindowRain.dropCount; i++) {
          final p = rain.positionOf(i);
          expect(p.dx, inInclusiveRange(0.0, 1.0));
          expect(p.dy, inInclusiveRange(0.0, 1.0));
        }
      }
    });

    test('a drop has a trail, and it is short', () {
      const rain = WindowRain(seconds: 1);
      for (var i = 0; i < WindowRain.dropCount; i++) {
        final trail = rain.trailOf(i);
        expect(trail, greaterThan(0));
        // A long trail is a scratch, not a drop of water.
        expect(trail, lessThan(0.2));
      }
    });
  });

  group('the rain draws', () {
    Picture paint(Rect window, double seconds) {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      WindowRain(seconds: seconds).paintOn(canvas, window);
      return recorder.endRecording();
    }

    test('it paints without throwing', () {
      expect(() => paint(win, 0), returnsNormally);
      expect(() => paint(win, 13.7), returnsNormally);
      expect(() => paint(win, 1000), returnsNormally);
    });

    test('a degenerate window is skipped rather than throwing', () {
      expect(() => paint(Rect.zero, 5), returnsNormally);
      expect(() => paint(const Rect.fromLTWH(0, 0, 1, 1), 5), returnsNormally);
      expect(
          () => paint(const Rect.fromLTWH(0, 0, 0, 500), 5), returnsNormally);
    });

    test('painting saves and restores the canvas', () {
      // The rain clips to the window; leaking that clip would erase the rest of
      // the room for every later painter in the same frame.
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final before = canvas.getSaveCount();
      const WindowRain(seconds: 1).paintOn(canvas, win);
      expect(canvas.getSaveCount(), before);
    });
  });

  group('the rain is actually wired to the app', () {
    // Wave 4's lesson and Wave 5's: a value that is right, computed in a method
    // nothing calls, and drawn by a painter nothing runs is not a feature.
    final home = File('lib/features/home/home_screen.dart').readAsStringSync();
    final settings =
        File('lib/features/settings/settings_screen.dart').readAsStringSync();
    final model = File('lib/core/models/app_settings.dart').readAsStringSync();

    test('the user can turn it on, and the choice is stored', () {
      expect(model, contains('bool windowRain'));
      expect(settings, contains('s.windowRain = v'));
      expect(settings, contains('_rain = settings.windowRain'));
      expect(settings, contains('windowRain'));
    });

    test('the home screen reads the setting', () {
      expect(home, contains('_rain = s.windowRain'));
    });

    test('the floor paints it inside the window frame', () {
      expect(home, contains('WindowRain(seconds:'));
      expect(home, contains('.paintOn(canvas, win)'));
    });

    test('the rain keeps moving between builds', () {
      // A fixed number would freeze the rain while the repaint notifier ticked.
      expect(home, contains('clock: () => _clock'));
      expect(home, contains('clock?.call()'));
    });

    test('rain keeps the floor repainting while it is on', () {
      expect(home, contains('if (_rain || _trail.prints.isNotEmpty'));
    });

    test('the new field is declared so no stored offset moves', () {
      // Isar orders properties alphabetically. `windowRain` must sort after
      // every existing property or a saved setting is reinterpreted as another.
      final field = RegExp(r'bool (\w+) = false;').allMatches(model);
      final names = field.map((m) => m.group(1)!).toList();
      expect(names.contains('windowRain'), isTrue);
      expect(
        names.where((n) => n.compareTo('windowRain') > 0),
        isEmpty,
        reason: 'a property sorting after windowRain would shift its offset',
      );
    });
  });
}
