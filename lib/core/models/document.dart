import 'package:isar/isar.dart';

part 'document.g.dart';

/// A file the person imported, after extraction.
///
/// Stored as `verbatim` text per page rather than as a summary: the summary is
/// an interpretation and can be regenerated, the source cannot. Keeping the
/// original is the only way an answer drawn from this can be checked against
/// what the document actually said.
///
/// **Isar offsets are positional and Isar 3 has no migrations**, so new
/// properties must sort *last* by database name. Anything added here later
/// needs a `@Name('z…')` prefix for the same reason `AppSettings` does — a
/// property that sorts into the middle of the list would shift every stored
/// row's meaning.
@collection
class Document {
  Id id = Isar.autoIncrement;

  /// File name without its directory, for the list row.
  ///
  /// Defaults to empty rather than being `late`. A `late` field here throws
  /// `LateInitializationError` the moment [displayTitle] is read on a record
  /// that has not been saved yet — which is exactly how `PetState.species`
  /// crashed once, and a document shown in a list before its first write is an
  /// ordinary state, not an error.
  String title = '';

  /// Where the file came from, for re-import and for showing the person that
  /// nothing was moved or renamed.
  String sourcePath = '';

  /// How the text was obtained: `embeddedText`, `optical` or
  /// `suppliedSidecar`. A string rather than an enum index because an enum
  /// gained a member would silently renumber every stored row.
  String kind = 'embeddedText';

  /// Mean confidence over the readable pages, 0..1.
  double confidence = 1.0;

  /// Page count of the file, including pages with no text.
  int pageCount = 0;

  late DateTime importedAt;

  /// The pages, as `page number\n text`, joined by a form feed.
  ///
  /// A single string rather than a linked collection: a document is read as a
  /// whole and never queried page by page, and one field means one write.
  String pagesText = '';

  /// What the person called it, if they renamed it. Empty means [title].
  String customTitle = '';

  /// Free-form labels the person gave it, separated by commas. Empty when
  /// untagged.
  ///
  /// A string rather than a `List<String>` for the same reason as
  /// [pagesText]: one column means one write, and a document is filtered by
  /// hand rather than queried by tag. The `@Name` prefix is not decoration —
  /// see the class comment. Isar orders properties by database name, and
  /// `zTags` sorts after every property above it, so this lands at the end
  /// and every stored row keeps its meaning.
  @Name('zTags')
  String tags = '';

  /// The folder the file was found in, when it came from the person's own
  /// storage rather than a one-file picker.
  ///
  /// Empty for every document imported from [document_tools_screen]'s single
  /// file picker, which is the old path and stays working. Filled only by the
  /// archive search, where "which folder was this in" is the question a person
  /// actually asks when they are looking for a file again.
  ///
  /// `zz` and not `z`: Isar orders columns by **database name**, and `zFolder`
  /// sorts *before* `zTags` — the last column before this batch — so a `z`
  /// prefix would slide under it and shift the offset of every row already
  /// stored. Three new columns take three prefixes in order: `zz`, `zzz`,
  /// `zzzz`.
  @Name('zzFolder')
  String folder = '';

  /// Last modification time of the source file, in milliseconds since epoch.
  ///
  /// Zero when unknown (the picker path). A "most recently changed first" sort
  /// is only truthful if it reads the file's own timestamp; using `importedAt`
  /// would sort by when this app happened to look, which is a different thing
  /// and would put a stale file above the one the person just edited.
  @Name('zzzModifiedAt')
  int modifiedAtMs = 0;

  /// Characters of readable text, so the list can say how much was found
  /// without decoding [pagesText] for every row.
  @Name('zzzzTextChars')
  int textChars = 0;

  /// The tags, trimmed and without empties.
  @ignore
  List<String> get tagList => tags
      .split(',')
      .map((t) => t.trim())
      .where((t) => t.isNotEmpty)
      .toList(growable: false);

  /// When the source file last changed, or [importedAt] when the filesystem
  /// did not tell us.
  @ignore
  DateTime get modifiedAt => modifiedAtMs > 0
      ? DateTime.fromMillisecondsSinceEpoch(modifiedAtMs)
      : importedAt;

  /// The name to show. Never empty, because a list row with no label is a bug
  /// the person cannot work around.
  String get displayTitle => customTitle.trim().isNotEmpty
      ? customTitle
      : (title.trim().isNotEmpty ? title : 'document');

  /// True when any of this text is a model's reading rather than the file's
  /// own characters.
  bool get isGuess => kind == 'optical';

  /// The pages, decoded from [pagesText].
  ///
  /// `@ignore` because this is a *view* of [pagesText], not a stored column:
  /// Isar reads a getter with a non-scalar return type as a property to
  /// persist and fails the whole generate step. The stored form is the single
  /// string, and this decodes it on demand.
  @ignore
  List<DocumentPage> get pages {
    if (pagesText.isEmpty) return const [];
    return pagesText.split('\u000C').where((chunk) {
      return chunk.trim().isNotEmpty;
    }).map((chunk) {
      final cut = chunk.indexOf('\n');
      if (cut < 0) return DocumentPage(number: 1, text: chunk);
      return DocumentPage(
        number: int.tryParse(chunk.substring(0, cut).trim()) ?? 1,
        text: chunk.substring(cut + 1),
      );
    }).toList(growable: false);
  }
}

/// One page, decoded for reading. Not a collection: see [Document.pagesText].
class DocumentPage {
  const DocumentPage({required this.number, required this.text});

  final int number;
  final String text;
}
