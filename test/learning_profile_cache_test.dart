import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/learning_profile.dart';
import 'package:rafiq/core/models/pet_state.dart';

/// The behaviour timer asks for the pet's learned preferences ten times a
/// second and the engine only ever reads them, so every ask used to decode the
/// same stored text again. Sixty parses a minute is not a leak; it is sixty
/// allocations on a phone already trying to hold sixty frames.
void main() {
  late int decodes;

  Map<String, double> countingDecode(String raw) {
    decodes++;
    return LearningProfile.decodeValues(raw);
  }

  late PetState pet;
  late LearningProfileReader reader;

  setUp(() {
    decodes = 0;
    pet = PetState();
    reader = LearningProfileReader(decode: countingDecode);
  });

  test('the same stored text is not decoded twice for the same pet', () {
    reader.forPet(pet);
    reader.forPet(pet);
    reader.forPet(pet);

    expect(decodes, 1,
        reason: 'the second and third reads answered from the text the first '
            'read had already parsed, and paid for a parse anyway');
  });

  test('learning something new is a new text and is decoded again', () {
    final profile = reader.forPet(pet);
    profile.learn('walking', 1.0);
    profile.writeTo(pet);

    expect(decodes, 1,
        reason: 'writing the profile back changed the stored text, so the '
            'next read must not trust the old parse');

    final learned = reader.forPet(pet).values;

    expect(decodes, 2);
    expect(learned['walking'], greaterThan(0),
        reason: 'the reader kept answering from before the lesson');
  });

  test('a caller editing the profile cannot edit what the reader remembers',
      () {
    final handed = reader.forPet(pet);
    handed.values['sleeping'] = 1.0;

    expect(reader.forPet(pet).values, isEmpty,
        reason: 'the reader handed out its own map, so an unwritten lesson '
            'silently became part of the pet');
    expect(decodes, 1);
  });

  test('a corrupt profile is read as nothing learned, once', () {
    pet.learningProfileJson = 'not json at all';

    expect(reader.forPet(pet).values, isEmpty);
    expect(reader.forPet(pet).values, isEmpty);
    expect(decodes, 1,
        reason: 'a failed decode is still an answer; retrying it ten times a '
            'second is the cost this reader exists to remove');
  });
}
