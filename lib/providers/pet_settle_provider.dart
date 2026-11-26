import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/feelings/feeling_response.dart';
import '../../render/dog/dog_brain.dart';
import '../../render/pet_2d/pet_emotion.dart';

/// A request from another screen that the animal change how it is sitting.
///
/// `AT-13`: the child names a feeling and the animal responds. The screen that
/// asks the question (`FeelingsScreen`) does not own a `DogBrain` — the home
/// screen does — so the request travels rather than the animal. Passing the
/// brain down would have made the feelings screen reach into a widget it does
/// not own, and building a second brain there would have animated an animal
/// nobody is watching.
///
/// Not a persistent setting: this is one act, consumed once. The home screen
/// applies it and clears it, so a settled posture is an event rather than a mode
/// that would keep re-applying on every rebuild.
class PetSettleRequest {
  const PetSettleRequest({
    required this.posture,
    required this.emotion,
    required this.seconds,
  });

  final DogPosture posture;
  final PetEmotion? emotion;
  final int seconds;
}

/// Null when nothing has been asked for.
final petSettleRequestProvider =
    NotifierProvider<PetSettleNotifier, PetSettleRequest?>(
  PetSettleNotifier.new,
);

class PetSettleNotifier extends Notifier<PetSettleRequest?> {
  @override
  PetSettleRequest? build() => null;

  /// Asks the animal to settle. A feeling with no response asks for nothing,
  /// which is the correct answer for "okay" rather than a no-op bug.
  void request(FeelingResponse? response) {
    if (response == null) return;
    state = PetSettleRequest(
      posture: response.posture,
      emotion: response.emotion,
      seconds: response.seconds,
    );
  }

  /// Called by whoever applied it. Clearing is what makes this a request
  /// rather than a mode: the animal settles once, not on every rebuild of the
  /// screen that asked.
  void consume() {
    state = null;
  }
}
