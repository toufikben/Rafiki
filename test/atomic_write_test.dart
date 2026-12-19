import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/utils/atomic_write.dart';
import 'package:rafiq/wellbeing/habits_store.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('atomic_write_test');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  File fileIn(String name) => File('${dir.path}${Platform.pathSeparator}$name');

  test('a write reaches the file and is valid JSON', () async {
    final file = fileIn('data.json');
    await writeAtomically(file, jsonEncode({'a': 1}));

    expect(jsonDecode(await file.readAsString()), {'a': 1});
  });

  test('the old contents survive until the new ones are complete', () async {
    // The failure this guards: writeAsString truncates the real file first, so
    // a kill in that window leaves an empty file that every loader reads as
    // "nothing saved yet" and then overwrites.
    final file = fileIn('data.json');
    await writeAtomically(file, jsonEncode({'a': 1}));

    await writeAtomically(file, jsonEncode({'a': 2}));

    expect(jsonDecode(await file.readAsString()), {'a': 2});
    // No temp files left behind: each rename consumed its own.
    final leftovers = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.tmp'))
        .toList();
    expect(leftovers, isEmpty);
  });

  test('two concurrent writes leave one whole file, never a mix', () async {
    final file = fileIn('data.json');
    final big = List<String>.generate(4000, (i) => 'entry-$i').join(',');

    await Future.wait([
      writeAtomically(file, jsonEncode({'v': big})),
      writeAtomically(file, jsonEncode({'v': 'small'})),
    ]);

    final raw = await file.readAsString();
    final decoded = jsonDecode(raw);
    expect(decoded, isA<Map>());
    expect(decoded['v'], anyOf(big, 'small'));
  });

  test('a write into a folder that does not exist fails without leaving junk',
      () async {
    final gone = Directory('${dir.path}${Platform.pathSeparator}gone');
    final file = File('${gone.path}${Platform.pathSeparator}data.json');

    await expectLater(writeAtomically(file, 'x'), throwsA(anything));

    expect(await gone.exists(), isFalse);
    final leftovers = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.tmp'))
        .toList();
    expect(leftovers, isEmpty);
  });

  test('the habit store round-trips through the atomic path', () async {
    final path = '${dir.path}${Platform.pathSeparator}habits.json';
    final store = HabitsStore(fileProvider: () async => File(path));

    await store.drinkWater();
    await store.setBedtime(22 * 60 + 30);

    final reopened = HabitsStore(fileProvider: () async => File(path));
    await reopened.load();

    expect(reopened.waterToday, store.waterToday);
    expect(reopened.bedtimeMinutes, 22 * 60 + 30);
    expect(jsonDecode(await File(path).readAsString()), isA<Map>());
  });
}
