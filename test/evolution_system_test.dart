import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/engine/evolution_system.dart';

void main() {
  group('EvolutionSystem', () {
    final born = DateTime(2026, 10, 1);
    PetState pet(int xp) => PetState()
      ..experiencePoints = xp
      ..birthDate = born;

    test('grows up with enough XP and enough days', () {
      final p = pet(400);
      expect(
          EvolutionSystem.checkEvolution(p, now: DateTime(2026, 10, 4)), true);
      expect(p.evolutionStage, 1);
    });

    test('XP alone is not enough: growing up takes real time', () {
      final p = pet(9000);
      expect(
          EvolutionSystem.checkEvolution(p, now: DateTime(2026, 10, 2)), false);
      expect(p.evolutionStage, 0);
      expect(EvolutionSystem.daysUntil(p, 1, DateTime(2026, 10, 2)), 2);
      expect(
          EvolutionSystem.checkEvolution(p, now: DateTime(2026, 10, 20)), true);
      expect(p.evolutionStage, 2,
          reason: 'teen at 14 days, adult waits for 45');
      expect(
          EvolutionSystem.checkEvolution(p, now: DateTime(2026, 11, 16)), true);
      expect(p.evolutionStage, 3);
    });

    test('stays a baby below the XP', () {
      final p = pet(150);
      expect(
          EvolutionSystem.checkEvolution(p, now: DateTime(2026, 12, 1)), false);
      expect(p.evolutionStage, 0);
    });

    test('scale factor increases with stage', () {
      final pet = PetState()..evolutionStage = 3;
      expect(EvolutionSystem.getScale(pet), 1.15);
    });
  });
}
