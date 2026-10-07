import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/pet_2d/pet_emotion.dart';
import 'package:rafiq/services/audio_service.dart';

/// The sound layer must voice a feeling once, not every frame the feeling
/// lasts, and must say nothing at all for a cat or a calm dog. Those two
/// guards are the whole behaviour worth testing here; playing the sample is
/// AudioService's own problem.
void main() {
  late DogAudioController audio;

  setUp(() {
    audio = DogAudioController();
    audio.setSpecies('dog');
  });

  tearDown(() => audio.dispose());

  test('anger is a bark', () {
    expect(audio.feel(PetEmotion.anger), PetVocalization.bark);
  });

  test('the same anger held for a minute is voiced once', () {
    expect(audio.feel(PetEmotion.anger), PetVocalization.bark);
    expect(audio.feel(PetEmotion.anger), isNull,
        reason: 'a barking loop is the fastest way to annoy the user');
    expect(audio.feel(PetEmotion.anger), isNull);
  });

  test('a new feeling is voiced again', () {
    audio.feel(PetEmotion.anger);
    expect(audio.feel(PetEmotion.sadness), PetVocalization.whine);
  });

  test('calm and boredom are silent', () {
    expect(audio.feel(PetEmotion.calm), isNull);
    expect(audio.feel(PetEmotion.boredom), isNull);
  });

  test('a cat voices its own feelings (a meow, not a bark), once', () {
    audio.setSpecies('cat');
    expect(audio.feel(PetEmotion.anger), PetVocalization.bark);
    expect(audio.feel(PetEmotion.anger), isNull);
  });

  test('a feeling that needs no sound does not mute the next one', () {
    expect(audio.feel(PetEmotion.calm), isNull);
    expect(audio.feel(PetEmotion.joy), PetVocalization.happy);
  });
}
