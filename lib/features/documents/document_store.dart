import 'dart:io';

import 'package:isar/isar.dart';

import '../../core/models/document.dart';
import '../../core/models/extracted_document.dart';
import '../../core/services/document_extractor.dart';
import '../../data/database.dart';

/// Reading and writing imported documents.
///
/// Thin on purpose: the extraction logic is in [DocumentExtractor] and the
/// storage shape is in [Document], so what lives here is only the translation
/// between the two plus the rule about what gets kept.
class DocumentStore {
  const DocumentStore();

  /// Imports [file], or returns why it could not.
  ///
  /// A file that is a scan is not stored: storing an entry with no text would
  /// put a row in the list that opens to nothing, and the person would have no
  /// way to tell a broken import from an empty document. The caller offers the
  /// optical path instead, and only a successful read is saved.
  Future<ImportOutcome> import(File file) async {
    final result = await const DocumentExtractor().extract(file);
    if (!result.ok) {
      return ImportOutcome.failed(result.problem ?? 'unreadable');
    }
    final document = result.document!;
    final saved = await saveFile(file, document);
    return ImportOutcome.saved(saved);
  }

  /// Writes an already-extracted document. Separated from [import] so the
  /// optical path can save what it read without the file being a PDF.
  Future<Document> saveFile(File file, ExtractedDocument extracted) async {
    final record = Document()
      ..title = _nameOf(file)
      ..sourcePath = file.path
      ..kind = _kindName(extracted.kind)
      ..confidence = extracted.confidence
      ..pageCount = extracted.pages.length
      ..importedAt = DateTime.now()
      ..pagesText = _encode(extracted);

    final isar = await _isar();
    await isar.writeTxn(() => isar.documents.put(record));
    return record;
  }

  Future<List<Document>> all() async {
    final isar = await _isar();
    return isar.documents.where().sortByImportedAtDesc().findAll();
  }

  /// The most recent document, or null when nothing has been imported.
  ///
  /// Used by the assistant to answer "what does my document say": one document
  /// assumed rather than a picker in a chat reply, because a person who has
  /// imported exactly one thing does not want to choose from a list of one.
  Future<Document?> latest() async {
    final isar = await _isar();
    return isar.documents.where().sortByImportedAtDesc().findFirst();
  }

  Future<void> remove(int id) async {
    final isar = await _isar();
    await isar.writeTxn(() => isar.documents.delete(id));
  }

  Future<void> rename(int id, String title) async {
    final isar = await _isar();
    await isar.writeTxn(() async {
      final record = await isar.documents.get(id);
      if (record == null) return;
      record.customTitle = title;
      await isar.documents.put(record);
    });
  }

  Future<Isar> _isar() async {
    // `init` is idempotent and shares its opening future, so calling it here
    // is free when startup already did. Reading `Database.isar` before that
    // would throw, and a document screen opened from a cold start is exactly
    // when that would happen.
    if (!Database.isReady) await Database.init();
    return Database.isar;
  }

  static String _nameOf(File file) {
    final name = file.path.split(Platform.pathSeparator).last;
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }

  static String _kindName(ExtractionKind kind) => switch (kind) {
        ExtractionKind.embeddedText => 'embeddedText',
        ExtractionKind.optical => 'optical',
        ExtractionKind.suppliedSidecar => 'suppliedSidecar',
      };

  /// Pages as `number\ntext`, joined by a form feed.
  ///
  /// The form feed is the separator because it cannot occur in extracted text
  /// (PDF text layers use it as a page break themselves, and it is stripped by
  /// the extractor), whereas a newline certainly can.
  static String _encode(ExtractedDocument document) => document.pages
      .map((page) => '${page.number}\n${page.text}')
      .join('\u000C');
}

/// What an import did.
class ImportOutcome {
  const ImportOutcome._({this.document, this.problem});

  factory ImportOutcome.saved(Document document) =>
      ImportOutcome._(document: document);

  factory ImportOutcome.failed(String problem) =>
      ImportOutcome._(problem: problem);

  final Document? document;

  /// One of the extractor's reasons: `scanned`, `password`, `damaged`,
  /// `tooLarge`, `unsupported`, `empty`, `missing`, `unreadable`.
  final String? problem;

  bool get ok => document != null;

  /// True when the file is readable but only the optical path can read it.
  bool get needsOptical => problem == 'scanned';
}
