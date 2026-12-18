import 'dart:io';

import 'package:isar/isar.dart';

import '../../core/models/document.dart';
import '../../core/services/document_extractor.dart';
import '../../core/services/file_archive_service.dart';
import '../../data/database.dart';
import 'document_store.dart';

/// What happened to one file when the archive tried to add it.
enum ArchiveAddOutcome {
  /// Text was extracted and stored; [id] is the new row.
  saved,

  /// Already in the list, by the same file name in the same folder.
  duplicate,

  /// The file has no readable text: a scan with no OCR pass yet, an archive
  /// this build cannot decode, a protected PDF.
  noText,

  /// The platform could not hand over the bytes.
  unreadable,
}

/// One attempt, so the screen can report "added 6, skipped 2 scans" honestly
/// rather than a bare success.
class ArchiveAddResult {
  const ArchiveAddResult(this.outcome, {this.id, this.problem});

  final ArchiveAddOutcome outcome;
  final int? id;
  final String? problem;

  bool get ok => outcome == ArchiveAddOutcome.saved;
}

/// Keeps the person's found files in the same store as their imported ones.
///
/// One collection, not two: "the invoice from the folder" and "the invoice I
/// imported" are the same kind of thing to read and to ask questions about, and
/// a second list would make the person search twice for one answer. What the
/// archive adds is provenance — [Document.folder] and [Document.modifiedAtMs] —
/// so the list can point back at where the file actually lives.
class DocumentArchive {
  const DocumentArchive({
    DocumentExtractor extractor = const DocumentExtractor(),
    FileArchiveService archive = const FileArchiveService(),
    DocumentStore store = const DocumentStore(),
  })  : _extractor = extractor,
        _archive = archive,
        _store = store;

  final DocumentExtractor _extractor;
  final FileArchiveService _archive;
  final DocumentStore _store;

  /// Reads [hit] and stores its text. The temporary copy the platform made is
  /// deleted either way: the text is the artefact, not a second copy of a file
  /// the person already has.
  Future<ArchiveAddResult> add(ArchiveHit hit) async {
    final isar = await _isar();
    final existing = await _findExisting(isar, hit);
    if (existing != null) {
      return ArchiveAddResult(ArchiveAddOutcome.duplicate, id: existing.id);
    }

    // The platform copies the file under its own name, because the cache name
    // carries a timestamp prefix and a mangled original. The extractor picks
    // its parser from the file name, so a PDF copied as `1730000000-file`
    // would be handed to the plain-text reader. The hit's name is the truth.
    final local = await _archive.materialise(hit, name: hit.name);
    if (local == null) {
      return const ArchiveAddResult(
        ArchiveAddOutcome.unreadable,
        problem: 'could not open the file',
      );
    }
    try {
      final extracted = await _extractor.extract(local);
      if (!extracted.ok || extracted.document == null) {
        return ArchiveAddResult(
          ArchiveAddOutcome.noText,
          problem: extracted.problem,
        );
      }
      // Written through [DocumentStore.saveFile] rather than by hand: that is
      // the one place that knows how a row is shaped, and a second copy of the
      // shape here would drift the moment one of them changes. Only the
      // provenance differs, and it is passed as arguments.
      final record = await _store.saveFile(
        local,
        extracted.document!,
        // The extension stays: `water.pdf` is what the person recognises, and
        // the reader has no other way to say "this is a PDF".
        title: hit.name,
        sourceUri: hit.uri,
        folder: hit.folder,
        modifiedAtMs: hit.modifiedAt.millisecondsSinceEpoch,
      );
      return ArchiveAddResult(ArchiveAddOutcome.saved, id: record.id);
    } finally {
      // Best effort: a cache file that will not delete is not worth failing an
      // import the person already saw succeed.
      try {
        await local.delete();
      } on FileSystemException {
        // Left for the OS to reclaim.
      }
    }
  }

  /// The stored row for [id], for the reader. Null when the write failed.
  Future<Document?> byId(int id) async {
    final isar = await _isar();
    return isar.documents.get(id);
  }

  /// The row already holding [hit], if any.
  ///
  /// Two tests, in order, because neither alone is right:
  ///
  /// * **The URI.** A file the person picked is stored with an empty folder,
  ///   exactly like a file found at the root of a granted folder. Matching on
  ///   name and folder would then call `report.pdf` from the picker the same
  ///   document as `report.pdf` at the root of Documents, and refuse to add the
  ///   second one. The URI is the identity the platform gave the file, so it
  ///   answers first.
  /// * **The name inside its folder.** Some providers hand back a different URI
  ///   for the same file after a reboot or a re-grant. Falling back to the name
  ///   within one folder still catches the copy that would otherwise appear
  ///   twice, and cannot collide across folders, where two files really are
  ///   two files.
  Future<Document?> _findExisting(Isar isar, ArchiveHit hit) async {
    final byUri =
        await isar.documents.filter().sourcePathEqualTo(hit.uri).findFirst();
    if (byUri != null) return byUri;
    final sameName =
        await isar.documents.filter().titleEqualTo(hit.name).findAll();
    for (final row in sameName) {
      if (row.folder == hit.folder) return row;
    }
    return null;
  }

  Future<Isar> _isar() async {
    if (!Database.isReady) await Database.init();
    return Database.isar;
  }
}
