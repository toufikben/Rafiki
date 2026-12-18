import 'package:flutter_test/flutter_test.dart';

import 'package:rafiq/core/services/file_archive_service.dart';

ArchiveHit _hit({
  required String uri,
  required String name,
  required String folder,
  int size = 1200,
  int mtime = 1770000000000,
}) =>
    ArchiveHit(
      uri: uri,
      name: name,
      folder: folder,
      sizeBytes: size,
      modifiedAt: DateTime.fromMillisecondsSinceEpoch(mtime),
      kind: 'text',
    );

void main() {
  group('collapsing two walks over one file', () {
    test('the same file seen via SAF and full storage is listed once', () {
      final hits = [
        _hit(
            uri: 'content://grant/invoices/water.pdf',
            name: 'water.pdf',
            folder: 'invoices'),
        _hit(
            uri: 'file:///storage/emulated/0/Documents/invoices/water.pdf',
            name: 'water.pdf',
            folder: 'Documents/invoices'),
      ];
      final collapsed = collapseDuplicateHits(hits);
      expect(collapsed, hasLength(1));
      // The first one wins: SAF is the default path and the grant is what the
      // person chose on purpose.
      expect(collapsed.single.uri, 'content://grant/invoices/water.pdf');
    });

    test('two files with the same name in different folders stay two', () {
      final hits = [
        _hit(uri: 'a', name: 'report.txt', folder: '2024', mtime: 1000),
        _hit(uri: 'b', name: 'report.txt', folder: '2025', mtime: 2000),
      ];
      expect(collapseDuplicateHits(hits), hasLength(2));
    });

    test('a provider reporting zero size or time does not collapse files', () {
      // DocumentFile.lastModified() and length() return 0 when unknown. Two
      // empty `notes.txt` are two files, not one.
      final hits = [
        _hit(uri: 'a', name: 'notes.txt', folder: 'X', size: 0, mtime: 0),
        _hit(uri: 'b', name: 'notes.txt', folder: 'Y', size: 0, mtime: 0),
      ];
      expect(collapseDuplicateHits(hits), hasLength(2));
    });

    test('same name and size but a different time is a different file', () {
      final hits = [
        _hit(uri: 'a', name: 'data.csv', folder: 'X', mtime: 1000),
        _hit(uri: 'b', name: 'data.csv', folder: 'X', mtime: 2000),
      ];
      expect(collapseDuplicateHits(hits), hasLength(2));
    });

    test('nothing to collapse leaves order untouched', () {
      final hits = [
        _hit(uri: 'a', name: 'one.txt', folder: 'X', mtime: 3000),
        _hit(uri: 'b', name: 'two.txt', folder: 'X', mtime: 2000),
      ];
      final out = collapseDuplicateHits(hits);
      expect(out.map((h) => h.name), ['one.txt', 'two.txt']);
    });

    test('same-side copies with equal metadata stay two', () {
      // Two file:// paths are never the two walkers meeting on one file;
      // collapsing them would hide a backup copy.
      final hits = [
        _hit(
            uri: 'file:///storage/emulated/0/Documents/water.pdf',
            name: 'water.pdf',
            folder: 'Documents'),
        _hit(
            uri: 'file:///storage/emulated/0/Download/water.pdf',
            name: 'water.pdf',
            folder: 'Download'),
      ];
      expect(collapseDuplicateHits(hits), hasLength(2));
    });

    test('cross-walk hits with unrelated folders stay two', () {
      // A file in a cloud grant and a different file with the same metadata
      // in shared storage are not one file just because the numbers match.
      final hits = [
        _hit(
            uri: 'content://drive/backup/water.pdf',
            name: 'water.pdf',
            folder: 'backup'),
        _hit(
            uri: 'file:///storage/emulated/0/Documents/water.pdf',
            name: 'water.pdf',
            folder: 'Documents'),
      ];
      expect(collapseDuplicateHits(hits), hasLength(2));
    });
  });
}
