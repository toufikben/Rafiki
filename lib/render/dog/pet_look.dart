import '../../core/models/pet_state.dart';
import 'dog_look.dart';

/// The pet's look, from what is saved on it.
extension PetLook on PetState {
  DogLook get look => DogLook.resolve(
        seed: lookSeed,
        lookJson: lookJson,
        outfitJson: outfitJson,
      );
}
