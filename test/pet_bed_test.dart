import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_look.dart';
import 'package:rafiq/render/dog/pet_bed.dart';

void main() {
  test('every pet has a cushion until it chooses another bed', () {
    expect(DogOutfit.fromJson('').bed, DogBed.cushion);
    // Outfits saved before beds existed.
    expect(DogOutfit.fromJson('{"h":"party","n":"none","g":"none","c":1}').bed,
        DogBed.cushion);
    final royal = const DogOutfit().copyWith(bed: DogBed.royal);
    expect(DogOutfit.fromJson(royal.toJson()).bed, DogBed.royal);
    expect(DogOutfit.fromJson(royal.copyWith(bed: DogBed.none).toJson()).bed,
        DogBed.none);
  });

  test('premium beds are the AnimAi+ four', () {
    expect(DogBed.values.where(BedPainter.isPremium).toSet(),
        {DogBed.cloud, DogBed.royal, DogBed.nightSky, DogBed.strawberry});
  });

  test('the bed puffs out when the pet sleeps and tucks away when it wakes',
      () {
    final brain = DogBrain(seed: 3);
    for (var i = 0; i < 120; i++) {
      brain.step(1 / 60, behavior: BehaviorType.idle);
    }
    expect(brain.skeleton.bed, lessThan(0.05));
    for (var i = 0; i < 240; i++) {
      brain.step(1 / 60, behavior: BehaviorType.sleeping);
    }
    expect(brain.skeleton.bed, closeTo(1, 0.1));
    for (var i = 0; i < 240; i++) {
      brain.step(1 / 60, behavior: BehaviorType.idle);
    }
    expect(brain.skeleton.bed, lessThan(0.1));
  });
}
