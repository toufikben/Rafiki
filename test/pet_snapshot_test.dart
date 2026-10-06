import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/services/pet_snapshot.dart';

void main() {
  PetState pet() => PetState()
    ..name = 'رفيق'
    ..species = 'dog'
    ..gender = 'f'
    ..hunger = 0.25
    ..stress = 0.4
    ..mood = 'hungry'
    ..asleep = true
    ..evolutionStage = 1
    ..birthDate = DateTime(2026, 1, 1)
    ..lastInteraction = DateTime(2026, 10, 6, 9)
    ..lastFed = DateTime(2026, 10, 6, 9)
    ..lastPlayed = DateTime(2026, 10, 6, 9)
    ..lastUpdated = DateTime(2026, 10, 6, 9);

  test('the floating pet gets back what the main app sent', () {
    final json = jsonEncode(PetSnapshot.encode(
      pet(),
      languageMode: 'ar',
      screen: const Size(360, 802),
    ));
    final data = PetSnapshot.decode(jsonDecode(json))!;
    expect(data.pet.name, 'رفيق');
    expect(data.pet.gender, 'f');
    expect(data.pet.hunger, 0.25);
    expect(data.pet.mood, 'hungry');
    expect(data.pet.asleep, isTrue);
    expect(data.pet.lastInteraction, DateTime(2026, 10, 6, 9));
    expect(data.languageMode, 'ar');
    expect(data.screen, const Size(360, 802));
  });

  test('garbage is ignored instead of drawing a broken pet', () {
    expect(PetSnapshot.decode(null), isNull);
    expect(PetSnapshot.decode('x'), isNull);
    expect(PetSnapshot.decode({'name': 3}), isNull);
  });

  test('written atomically and read back from disk', () async {
    final dir = await Directory.systemTemp.createTemp('snap');
    PetSnapshot.directory = () async => dir;
    await PetSnapshot.write(pet(), languageMode: 'en');
    final data = await PetSnapshot.read();
    expect(data?.pet.name, 'رفيق');
    expect(data?.languageMode, 'en');
    // Two saves at once are queued, and no temp file is left behind.
    await Future.wait([
      PetSnapshot.write(pet(), languageMode: 'ar'),
      PetSnapshot.write(pet(), languageMode: 'en'),
    ]);
    expect((await PetSnapshot.read())?.languageMode, 'en');
    expect(dir.listSync().where((f) => f.path.endsWith('.tmp')), isEmpty);
    await PetSnapshot.delete();
    expect(await PetSnapshot.read(), isNull);
    await dir.delete(recursive: true);
  });
}
