import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/engine/evolution_system.dart';

void main() {
  group('N-07 months-long growth', () {
    final born = DateTime(2026, 1, 1);
    PetState pet(int xp) => PetState()
      ..experiencePoints = xp
      ..birthDate = born;

    test('there is a stage beyond 45 days', () {
      expect(EvolutionSystem.stages.length, 5);
      final last = EvolutionSystem.stages.last;
      expect(last.index, 4);
      expect(last.minAgeDays, 180);
      expect(last.name, 'Elder');
    });

    test('the last stage takes six real months even with all the XP', () {
      final p = pet(999999);
      // XP is not the gate. Day 46 is Adult (min 45), not Elder.
      expect(
        EvolutionSystem.checkEvolution(p, now: DateTime(2026, 2, 16)),
        true,
      );
      expect(p.evolutionStage, 3);
      // Day 179 - still Adult, one day before the six-month gate.
      expect(
          EvolutionSystem.checkEvolution(p, now: DateTime(2026, 6, 29)), false);
      expect(p.evolutionStage, 3);
      expect(EvolutionSystem.daysUntil(p, 4, DateTime(2026, 6, 29)), 1);
      // On day 180, Elder.
      expect(
          EvolutionSystem.checkEvolution(p, now: DateTime(2026, 6, 30)), true);
      expect(p.evolutionStage, 4);
    });

    test('the stages stay ordered by both XP and days', () {
      for (var i = 1; i < EvolutionSystem.stages.length; i++) {
        final prev = EvolutionSystem.stages[i - 1];
        final next = EvolutionSystem.stages[i];
        expect(next.requiredXP, greaterThan(prev.requiredXP));
        expect(next.minAgeDays, greaterThan(prev.minAgeDays));
        expect(next.scaleFactor, greaterThan(prev.scaleFactor));
      }
    });

    test('a pet never skips the elder stage on the way up', () {
      final p = pet(999999)..evolutionStage = 3;
      expect(
          EvolutionSystem.checkEvolution(p, now: DateTime(2026, 6, 29)), false);
      expect(p.evolutionStage, 3);
    });

    test('scale grows at each stage, including the last', () {
      expect(EvolutionSystem.getScale(PetState()..evolutionStage = 4), 1.22);
    });

    test('daysUntil is zero from the last stage', () {
      final p = pet(999999)..evolutionStage = 4;
      expect(EvolutionSystem.daysUntil(p, 4, DateTime(2026, 7, 1)), 0);
    });
  });
}
