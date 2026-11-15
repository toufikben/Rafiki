import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/pet_action.dart';
import 'package:rafiq/core/models/behavior_type.dart';

/// The action layer advertises behaviour names to the model and the engine
/// executes them by name. If the two lists drift, the model is told to ask
/// for something the engine silently drops, which looks like the pet ignoring
/// a command.
void main() {
  test('knownBehaviors matches BehaviorType exactly', () {
    final engine = BehaviorType.values.map((t) => t.name).toSet();
    expect(
      PetAction.knownBehaviors,
      equals(engine),
      reason: 'PetAction.knownBehaviors and BehaviorType have drifted apart',
    );
  });

  test('every behaviour name resolves back to a BehaviorType', () {
    for (final name in PetAction.knownBehaviors) {
      final match = BehaviorType.values.where((t) => t.name == name);
      expect(match, hasLength(1), reason: '"$name" is not a BehaviorType');
    }
  });
}
