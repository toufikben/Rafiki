import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/play/show_tell_store.dart';

void main() {
  group('ShowTellStore', () {
    test('round-trips a photo and its caption', () async {
      final dir = await Directory.systemTemp.createTemp('showtell_a');
      final store = ShowTellStore(
          fileProvider: () async => File('${dir.path}/show_tell.json'));
      await store.add(ShowTellEntry(
        path: '/pictures/one.jpg',
        caption: 'funny',
        at: DateTime(2026, 11, 29),
      ));
      final reloaded = ShowTellStore(
          fileProvider: () async => File('${dir.path}/show_tell.json'));
      await reloaded.load();
      expect(reloaded.entries, hasLength(1));
      expect(reloaded.entries.first.path, '/pictures/one.jpg');
      expect(reloaded.entries.first.caption, 'funny');
      await dir.delete(recursive: true);
    });

    test('a corrupt file does not keep the app from starting', () async {
      final dir = await Directory.systemTemp.createTemp('showtell_b');
      final file = File('${dir.path}/show_tell.json');
      await file.writeAsString('{not json');
      final store = ShowTellStore(fileProvider: () async => file);
      await store.load();
      expect(store.entries, isEmpty);
      await dir.delete(recursive: true);
    });

    test('malformed entries are dropped, valid ones kept', () async {
      final dir = await Directory.systemTemp.createTemp('showtell_c');
      final file = File('${dir.path}/show_tell.json');
      await file.writeAsString(
        '[{"p":"ok.jpg","c":"happy","at":1},{"p":3}]',
      );
      final store = ShowTellStore(fileProvider: () async => file);
      await store.load();
      expect(store.entries, hasLength(1));
      expect(store.entries.first.caption, 'happy');
      await dir.delete(recursive: true);
    });

    test('clear removes every entry', () async {
      final dir = await Directory.systemTemp.createTemp('showtell_d');
      final store = ShowTellStore(
          fileProvider: () async => File('${dir.path}/show_tell.json'));
      await store.add(ShowTellEntry(
        path: 'x.jpg',
        caption: 'quiet',
        at: DateTime(2026, 11, 29),
      ));
      expect(store.entries, isNotEmpty);
      await store.clear();
      expect(store.entries, isEmpty);
      await dir.delete(recursive: true);
    });

    test('the in-memory store keeps its seed without touching a file',
        () async {
      final store = ShowTellStore.inMemory([
        ShowTellEntry(
            path: 'y.jpg', caption: 'soft', at: DateTime(2026, 11, 29)),
      ]);
      await store.load();
      await store.add(ShowTellEntry(
        path: 'z.jpg',
        caption: 'loud',
        at: DateTime(2026, 11, 30),
      ));
      expect(store.entries.map((e) => e.caption), ['soft', 'loud']);
    });
  });
}
