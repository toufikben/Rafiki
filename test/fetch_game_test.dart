import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/home/fetch_game.dart';

void main() {
  test('a full game: throw, land, fetch, bring back, drop, finish', () {
    final game = FetchGame(random: math.Random(1));
    final phases = <FetchPhase>[];
    game.throwBall(worldWidth: 350, worldHeight: 550);
    expect(game.phase, FetchPhase.flying);

    // Flight: the dog is told where the ball will land.
    var target = game.step(0.1, const Offset(175, 300), onPhase: phases.add);
    expect(target, isNotNull);
    expect(game.height, greaterThan(0));
    for (var i = 0; i < 12; i++) {
      game.step(0.1, const Offset(175, 300), onPhase: phases.add);
    }
    expect(game.phase, FetchPhase.lying);
    expect(game.height, 0);

    // The dog reaches the ball and picks it up.
    target = game.step(0.016, game.ball, onPhase: phases.add);
    expect(game.phase, FetchPhase.carried);
    expect(target, FetchGame.home);

    // It brings it home and drops it.
    game.step(0.016, FetchGame.home, onPhase: phases.add);
    expect(game.phase, FetchPhase.dropped);

    // The ball lingers a moment, then the game ends.
    for (var i = 0; i < 30; i++) {
      game.step(0.1, FetchGame.home, onPhase: phases.add);
    }
    expect(game.phase, FetchPhase.idle);
    expect(phases, [
      FetchPhase.lying,
      FetchPhase.carried,
      FetchPhase.dropped,
      FetchPhase.idle,
    ]);
  });

  test('the ball lands inside the world', () {
    final rng = math.Random(7);
    for (var i = 0; i < 50; i++) {
      final game = FetchGame(random: rng);
      game.throwBall(worldWidth: 350, worldHeight: 550);
      for (var k = 0; k < 20; k++) {
        game.step(0.1, Offset.zero);
      }
      expect(game.ball.dx, inInclusiveRange(0, 350));
      expect(game.ball.dy, inInclusiveRange(0, 550));
    }
  });
}
