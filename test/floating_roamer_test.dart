import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/pet_2d/floating_pet_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  FloatingRoamer roamer(List<double> moves, {int seed = 3}) => FloatingRoamer(
        windowWidth: 170,
        windowHeight: 200,
        random: math.Random(seed),
        move: (x, y) async => moves.add(x),
      );

  test('after resting it sets off and actually moves the window', () {
    final moves = <double>[];
    final r = roamer(moves);
    for (var i = 0; i < 600; i++) {
      r.step(1 / 30, asleep: false);
    }
    expect(moves, isNotEmpty, reason: 'the window travelled');
  });

  test('walking speed is reported for the legs while moving', () {
    final moves = <double>[];
    final r = roamer(moves);
    var sawSpeed = false;
    for (var i = 0; i < 900; i++) {
      r.step(1 / 30, asleep: false);
      if (r.mode == RoamMode.walk && r.speed.abs() > 0) sawSpeed = true;
    }
    expect(sawSpeed, isTrue);
  });

  test('a sleeping pet parks and the window stops moving', () {
    final moves = <double>[];
    final r = roamer(moves);
    for (var i = 0; i < 300; i++) {
      r.step(1 / 30, asleep: true);
    }
    expect(r.mode, RoamMode.sleep);
    expect(r.speed, 0);
    expect(moves, isEmpty);
  });

  test('sometimes it sneaks to an edge and peeks', () {
    var peeked = false;
    for (var seed = 0; seed < 12 && !peeked; seed++) {
      final r = roamer(<double>[], seed: seed);
      for (var i = 0; i < 3000; i++) {
        r.step(1 / 30, asleep: false);
        if (r.mode == RoamMode.peek) {
          peeked = true;
          break;
        }
      }
    }
    expect(peeked, isTrue);
  });

  test('dragged by the user, it rests where it was put', () {
    final r = roamer(<double>[]);
    r.placedAt(120, 300);
    expect(r.x, 120);
    expect(r.y, 300);
    expect(r.mode, RoamMode.rest);
  });
}
