import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/models/document.dart';
import '../../core/models/extracted_document.dart';
import '../../core/services/optical_reader.dart';
import '../../core/services/page_scanner.dart';
import '../../l10n/app_localizations.dart';
import '../../ai/invoice_parser.dart';
import 'document_speech.dart';
import 'document_archive_screen.dart';
import 'document_store.dart';
import 'document_tools_screen.dart';
import 'invoice_confirm_screen.dart';

/// The list of imported documents.
///
/// Deliberately a list and not a reader: the reader is [DocumentReaderScreen],
/// and a list that does both is how a file manager becomes a word processor.
class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  final DocumentStore _store = const DocumentStore();
  List<Document> _documents = const [];
  List<String> _tags = const [];
  String? _activeTag;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final documents = await _store.all();
      final tags = await _store.allTags();
      if (!mounted) return;
      setState(() {
        _documents = documents;
        _tags = tags;
        // A filter that no longer matches anything is cleared rather than left
        // showing an empty list: the tag was deleted with the last document that
        // carried it, and an empty screen with no explanation reads as data loss.
        if (_activeTag != null && !tags.contains(_activeTag)) _activeTag = null;
        _loading = false;
      });
    } catch (error) {
      // A store that cannot be read — a database that failed to open, a
      // migration that threw — left `_loading` true forever: the screen showed
      // a spinner with no way out and no word about why, and this is the first
      // screen a person opens when they come back to their documents.
      debugPrint('documents: load failed: $error');
      if (!mounted) return;
      setState(() => _loading = false);
      _say(AppLocalizations.of(context)!.documentToolFailed);
    }
  }

  Future<void> _import() async {
    if (_busy) return;
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context)!;
    try {
      // `withData: false` because a large document is read from its path; the
      // bytes would double the memory the extraction is about to use.
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'txt', 'md'],
      );
      final path = picked?.path;
      if (path == null) return;
      if (!mounted) return;

      final outcome = await _store.import(File(path));
      if (!mounted) return;

      if (outcome.ok) {
        await _load();
        if (!mounted) return;
        // Opening the document they just imported is what they wanted; a
        // snack bar alone would leave them to find it in the list themselves.
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DocumentReaderScreen(document: outcome.document!),
          ),
        );
        return;
      }

      if (outcome.needsOptical) {
        await _offerOptical(File(path));
        return;
      }
      _say(_problemText(l10n, outcome.problem));
    } catch (_) {
      _say(l10n.documentToolFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Takes a photo of a receipt and routes it to the confirmation screen.
  ///
  /// The photo is wanted rather than a file, because a receipt is captured in
  /// the hand at the till, not saved to disk first.
  ///
  /// Nothing is written to the document store. A bill is not a document to read
  /// later; it is a set of numbers to check once, and keeping the photograph
  /// would be keeping a picture of what someone bought.
  Future<void> _checkReceipt() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() => _busy = true);
    try {
      ScanAttempt attempt;
      try {
        attempt = await const PageScanner().scan();
      } catch (_) {
        if (mounted) _say(l10n.invoiceCameraFailed);
        return;
      }
      if (!mounted) return;
      // Cancel is silence: the person pressed back and owes nobody an explanation.
      // A camera that failed is different, and the sentence names the permission
      // because that is the usual cause.
      if (attempt.cancelled) return;
      if (!attempt.ok || attempt.page == null) {
        _say(l10n.invoiceCameraFailed);
        return;
      }

      final page = attempt.page!;
      try {
        // The busy flag stays on through reading and confirming: releasing it
        // right after the photo is taken would let a second import or receipt
        // start on top of the one being read.
        await _offerOptical(page.file, asInvoice: true);
      } finally {
        // The scan is a temporary file the camera or Play services made. It is
        // deleted whether or not the person confirmed, so a photo of a receipt
        // does not outlive the check that used it.
        try {
          if (await page.file.exists()) await page.file.delete();
        } catch (_) {}
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Offers to read a scan, asks which language, and says what that means.
  ///
  /// The confirmation is not ceremony: the result is a guess, it takes seconds
  /// per page on a phone, and a person is entitled to both facts before they
  /// spend the time rather than after.
  ///
  /// The language is asked rather than guessed. A French page read as Arabic
  /// produces plausible-looking garbage, and the person would not know why —
  /// worse than not reading it at all. The default is the app's own language,
  /// which is right most of the time and is one tap away from wrong.
  Future<void> _offerOptical(
    File file, {
    bool asInvoice = false,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final appLanguage = Localizations.localeOf(context).languageCode;
    var selected = OpticalReader.defaultFor(appLanguage);
    final isPdf = file.path.toLowerCase().endsWith('.pdf');

    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(l10n.documentGuess),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isPdf
                  ? l10n.documentReadingScanPdf
                  : l10n.documentReadingScan),
              const SizedBox(height: 16),
              Text(
                l10n.documentScanLanguage,
                style: Theme.of(ctx).textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              // A dropdown rather than radio tiles: six languages, and only one
              // is ever chosen. The cost of each is stated in the same place,
              // because 59 MB of models in the APK is not a detail.
              DropdownButtonFormField<String>(
                initialValue: selected,
                isExpanded: true,
                items: [
                  for (final language in OpticalReader.shipped)
                    DropdownMenuItem(
                      value: language.code,
                      child: Text(
                        '${_languageName(l10n, language.code)} '
                        '(${(language.trainedDataBytes / 1048576).toStringAsFixed(1)} MB)',
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setLocal(() => selected = value);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.documentScanCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.documentScanConfirm),
            ),
          ],
        ),
      ),
    );
    if (agreed != true || !mounted) return;
    await _readAndRoute(file, l10n, selected, asInvoice: asInvoice);
  }

  /// Reads the page once in [selected] and routes the result.
  ///
  /// Separate from the dialog so the retry the detector suggests does not have to
  /// walk back through a confirmation the person already gave. [isRetry] stops a
  /// second suggestion from producing a second retry: a page that genuinely mixes
  /// scripts would otherwise loop, and looping costs the person minutes to prove
  /// nothing.
  Future<void> _readAndRoute(
    File file,
    AppLocalizations l10n,
    String selected, {
    bool asInvoice = false,
    bool isRetry = false,
  }) async {
    final ExtractionResult result;
    try {
      final tessData = await _tessDataParent(selected);
      if (!mounted) return;
      result = file.path.toLowerCase().endsWith('.pdf')
          ? await const OpticalReader().readPdf(
              file,
              tessDataPath: tessData,
              language: selected,
            )
          : await const OpticalReader().read(
              file,
              tessDataPath: tessData,
              language: selected,
            );
    } catch (_) {
      _say(l10n.documentToolFailed);
      return;
    }
    if (!mounted) return;

    if (!result.ok) {
      _say(_problemText(l10n, result.problem));
      return;
    }

    // A second script was found on the page. The reading is kept — it is
    // already in hand — but the person is told before it becomes a saved
    // document, because a Persian page read by the Arabic model is different
    // words rather than garbage, and saving it silently is the failure this
    // check exists to prevent.
    final hint = result.document!.languageHint;
    if (hint != null && !isRetry) {
      final reread = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.documentOtherScript),
          content: Text(
            l10n.documentOtherScriptBody(
              _languageName(l10n, hint.code),
              _languageName(l10n, selected),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.documentKeepReading),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.documentReadAgain),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (reread == true) {
        await _readAndRoute(
          file,
          l10n,
          hint.code,
          asInvoice: asInvoice,
          isRetry: true,
        );
        return;
      }
    }

    if (result.skippedPages > 0) {
      _say(l10n.documentScanPartial(result.skippedPages));
    }

    // A receipt is not saved as a document. Saving it would put a photo of a
    // bill in the same list as books and PDFs, where its numbers are the point
    // and its prose is not. Instead it goes to the confirmation screen, where
    // every number is corrected before anything is recorded.
    if (asInvoice) {
      final page = result.document!.readable.isEmpty
          ? ''
          : result.document!.readable.first.text;
      final reading = const InvoiceParser().read(page);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => InvoiceConfirmScreen(reading: reading),
        ),
      );
      return;
    }

    final Document saved;
    try {
      saved = await _store.saveFile(file, result.document!);
    } catch (_) {
      _say(l10n.documentToolFailed);
      return;
    }
    if (!mounted) return;
    await _load();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DocumentReaderScreen(document: saved),
      ),
    );
  }

  /// The directory that *contains* `tessdata`, which is what Android wants.
  ///
  /// The traineddata files ship as Flutter assets, which live inside the APK
  /// rather than on the filesystem, so they are copied out on first use.
  ///
  /// **One language at a time, not the whole set.** The eight shipped models
  /// are 70 MB together. Writing all of them the first time a person scans a
  /// page means 70 MB of disk and several seconds of blocking work before the
  /// first word appears, on a phone that may have less free space than that.
  /// The scan knows its language before it starts, so only that model is
  /// written; the others follow if and when they are asked for.
  ///
  /// The marker records which models are on disk *and* which build wrote them.
  /// A bare "done" flag would be wrong in exactly the case that matters:
  /// swapping `tessdata_fast` for `tessdata_best` leaves eight files with the
  /// right names and the wrong contents, and Tesseract would read Arabic with
  /// a model this build no longer ships.
  Future<String> _tessDataParent(String language) async {
    final support = await getApplicationSupportDirectory();
    final tessdata = Directory('${support.path}/tessdata');
    final marker = File('${tessdata.path}/.extracted');
    final want = _tessDataSignature(language);

    if (await marker.exists()) {
      final written = (await marker.readAsString()).trim().split('\n').toSet();
      if (written.contains(want)) return support.path;
    }

    await tessdata.create(recursive: true);
    final bytes =
        await rootBundle.load('assets/tessdata/$language.traineddata');
    final path = '${tessdata.path}/$language.traineddata';
    final size = (await File(path).exists()) ? await File(path).length() : -1;
    if (size != bytes.lengthInBytes) {
      await File(path).writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    }

    // Appended, not overwritten: the set of models on disk grows as languages
    // are used, and each line is one model plus the build that wrote it.
    final existing =
        (await marker.exists()) ? (await marker.readAsString()).trim() : '';
    final lines = existing.isEmpty ? <String>[] : existing.split('\n');
    if (!lines.contains(want)) lines.add(want);
    await marker.writeAsString(lines.join('\n'), flush: true);
    return support.path;
  }

  /// A stable fingerprint of one model: code and byte length.
  ///
  /// Not a hash of the bytes. The only way a model changes here is by being
  /// replaced wholesale, and the lengths differ between `fast` and `best` for
  /// every single language, so length is a sufficient signal and costs nothing.
  String _tessDataSignature(String language) {
    final model = OpticalReader.languageFor(language);
    return '${model?.code ?? language}:${model?.trainedDataBytes ?? 0}';
  }

  /// A language's name, in the app's language.
  String _languageName(AppLocalizations l10n, String code) => switch (code) {
        'ara' => l10n.languageArabic,
        'fas' => l10n.languagePersian,
        'urd' => l10n.languageUrdu,
        'fra' => l10n.languageFrench,
        'eng' => l10n.languageEnglish,
        'tur' => l10n.languageTurkish,
        'spa' => l10n.languageSpanish,
        'deu' => l10n.languageGerman,
        _ => code,
      };

  String? _problemText(AppLocalizations l10n, String? problem) =>
      switch (problem) {
        'password' => l10n.documentPassword,
        'damaged' => l10n.documentDamaged,
        'tooLarge' => l10n.documentTooLarge,
        'unsupported' => l10n.documentUnsupported,
        'empty' => l10n.documentEmpty,
        'missing' => l10n.documentMissing,
        'noLanguage' || 'noLanguageData' => l10n.documentNoLanguage,
        'noText' => l10n.documentNoText,
        _ => l10n.documentUnreadable,
      };

  void _say(String? message) {
    if (message == null || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmDelete(Document document) async {
    final l10n = AppLocalizations.of(context)!;
    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l10n.documentDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.documentScanCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.documentDelete),
          ),
        ],
      ),
    );
    if (agreed != true) return;
    try {
      await _store.remove(document.id);
    } catch (error) {
      debugPrint('documents: delete failed: $error');
      _say(AppLocalizations.of(context)!.actionFailed);
      return;
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.documents),
        actions: [
          // Folder search, beside Import: same destination, different door.
          // Import reads one file the person points at; this looks across the
          // folders they granted and can find something they have forgotten
          // the name of.
          IconButton(
            tooltip: l10n.archiveSearch,
            icon: const Icon(Icons.folder_open_rounded),
            onPressed: _busy
                ? null
                : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DocumentArchiveScreen(),
                      ),
                    ),
          ),
          // The receipt path is separate from Import on purpose. Import takes a
          // PDF or a text file; this takes a photograph of a bill and ends at a
          // confirmation screen rather than in the document list. One button
          // that silently changed meaning by file type would be a surprise.
          IconButton(
            tooltip: l10n.invoiceRowAction,
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: _busy ? null : _checkReceipt,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : _import,
        icon: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.add_rounded),
        label: Text(_busy ? l10n.documentReading : l10n.documentImport),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _documents.isEmpty
              ? _EmptyState(hint: l10n.documentsEmptyHint)
              : Column(
                  children: [
                    if (_tags.isNotEmpty)
                      SizedBox(
                        height: 48,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: FilterChip(
                                label: Text(l10n.documentFilterAll),
                                selected: _activeTag == null,
                                onSelected: (_) =>
                                    setState(() => _activeTag = null),
                              ),
                            ),
                            for (final tag in _tags)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: FilterChip(
                                  label: Text(tag),
                                  selected: _activeTag == tag,
                                  onSelected: (on) => setState(
                                    () => _activeTag = on ? tag : null,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: _visibleDocuments.isEmpty
                          ? Center(child: Text(l10n.documentNoTagMatch))
                          : ListView.separated(
                              padding: const EdgeInsets.only(bottom: 96),
                              itemCount: _visibleDocuments.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1),
                              itemBuilder: (ctx, i) {
                                final doc = _visibleDocuments[i];
                                return ListTile(
                                  leading: Icon(
                                    doc.isGuess
                                        ? Icons.image_outlined
                                        : Icons.description_outlined,
                                  ),
                                  title: Text(doc.displayTitle),
                                  subtitle: Text(
                                    // The provenance is on the row, not hidden in a detail
                                    // screen: "where did this come from" is the first
                                    // question a person asks about text they did not type.
                                    // For a file from the folder search that answer is the
                                    // folder itself, which is why it comes first.
                                    '${doc.folder.isEmpty ? '' : '${doc.folder} · '}'
                                    '${l10n.documentPages(doc.pageCount)} · '
                                    '${doc.isGuess ? l10n.documentGuess : l10n.documentExact}',
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(
                                        Icons.delete_outline_rounded),
                                    tooltip: l10n.documentDelete,
                                    onPressed: () => _confirmDelete(doc),
                                  ),
                                  onTap: () async {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            DocumentReaderScreen(document: doc),
                                      ),
                                    );
                                    // A rename or a tag change made on the reader must
                                    // show on the list behind it when the person comes
                                    // back, which is the only moment it can be seen.
                                    if (mounted) await _load();
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
    );
  }

  /// The documents the active tag allows, newest first.
  List<Document> get _visibleDocuments {
    final tag = _activeTag;
    if (tag == null) return _documents;
    return _documents
        .where((doc) => doc.tagList.any(
              (t) => t.toLowerCase() == tag.toLowerCase(),
            ))
        .toList(growable: false);
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.hint});
  final String hint;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.article_outlined,
                size: 56, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(l10n.documentsEmpty, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Reading one document, with a search that says where it found the text.
class DocumentReaderScreen extends StatefulWidget {
  const DocumentReaderScreen({super.key, required this.document});

  final Document document;

  @override
  State<DocumentReaderScreen> createState() => _DocumentReaderScreenState();
}

class _DocumentReaderScreenState extends State<DocumentReaderScreen> {
  final TextEditingController _query = TextEditingController();
  final DocumentStore _store = const DocumentStore();
  String _needle = '';
  late Document _document = widget.document;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// Reloads after a change made from a menu action.
  ///
  /// The row is re-read rather than patched in place: `customTitle` and `tags`
  /// are written through the store, and a screen holding its own copy is how a
  /// rename appears on the list and not on the page behind it.
  Future<void> _reload() async {
    final all = await _store.all();
    Document? fresh;
    for (final doc in all) {
      if (doc.id == _document.id) {
        fresh = doc;
        break;
      }
    }
    if (!mounted || fresh == null) return;
    setState(() => _document = fresh!);
  }

  Future<void> _rename() async {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController(text: _document.displayTitle);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.documentRename),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: l10n.documentRename),
          onSubmitted: (value) => Navigator.of(ctx).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.documentScanCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: Text(l10n.documentRename),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    try {
      await _store.rename(_document.id, name.trim());
    } catch (error) {
      debugPrint('documents: rename failed: $error');
      _say(AppLocalizations.of(context)!.actionFailed);
      return;
    }
    await _reload();
  }

  Future<void> _editTags() async {
    final l10n = AppLocalizations.of(context)!;
    final controller =
        TextEditingController(text: _document.tagList.join('، '));
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.documentTags),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(hintText: l10n.documentTagsHint),
              onSubmitted: (value) => Navigator.of(ctx).pop(value),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.documentTagsHelp,
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.documentScanCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: Text(l10n.documentTags),
          ),
        ],
      ),
    );
    controller.dispose();
    if (raw == null) return;
    // Both the Arabic and the Latin comma, because the keyboard a person has
    // decides which one they can type and both are ordinary separators here.
    final tags = raw.replaceAll('،', ',').split(',').toList();
    try {
      await _store.setTags(_document.id, tags);
    } catch (error) {
      debugPrint('documents: tag save failed: $error');
      _say(AppLocalizations.of(context)!.actionFailed);
      return;
    }
    await _reload();
  }

  void _open(Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pages = _document.pages;
    final needle = _needle.trim().toLowerCase();
    final matches = needle.isEmpty
        ? pages
        : pages
            .where((page) => page.text.toLowerCase().contains(needle))
            .toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: Text(_document.displayTitle),
        actions: [
          // Reads what is on screen, not the whole file: the list above may be
          // filtered by the search box, and reading pages the person filtered
          // out would be the app ignoring its own search.
          DocumentSpeakButton(
            text: () => matches.map((p) => p.text).join('\n\n'),
          ),
          PopupMenuButton<String>(
            tooltip: l10n.documentMore,
            onSelected: (value) {
              switch (value) {
                case 'ask':
                  _open(DocumentAskScreen(document: _document));
                case 'summarise':
                  _open(DocumentRunScreen(
                    document: _document,
                    translate: false,
                  ));
                case 'translate':
                  _open(DocumentRunScreen(
                    document: _document,
                    translate: true,
                  ));
                case 'compare':
                  _open(DocumentComparePickerScreen(current: _document));
                case 'rename':
                  unawaited(_rename());
                case 'tags':
                  unawaited(_editTags());
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'ask',
                child: ListTile(
                  leading: const Icon(Icons.help_outline_rounded),
                  title: Text(l10n.documentAsk),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'summarise',
                child: ListTile(
                  leading: const Icon(Icons.short_text_rounded),
                  title: Text(l10n.documentSummarize),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'translate',
                child: ListTile(
                  leading: const Icon(Icons.translate_rounded),
                  title: Text(l10n.documentTranslate),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'compare',
                child: ListTile(
                  leading: const Icon(Icons.compare_arrows_rounded),
                  title: Text(l10n.documentCompare),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'rename',
                child: ListTile(
                  leading: const Icon(Icons.drive_file_rename_outline_rounded),
                  title: Text(l10n.documentRename),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'tags',
                child: ListTile(
                  leading: const Icon(Icons.label_outline_rounded),
                  title: Text(l10n.documentTags),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _query,
              onChanged: (value) => setState(() => _needle = value),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: l10n.documentSearch,
                border: const OutlineInputBorder(),
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          if (_document.isGuess)
            // The one thing that must never scroll away: text read from a
            // picture can be wrong, and a person checking a quotation needs to
            // see that while reading, not remember it.
            Material(
              color: Theme.of(context).colorScheme.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.documentGuess,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_document.tagList.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tag in _document.tagList)
                    Chip(
                      label: Text(tag),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ),
          Expanded(
            child: matches.isEmpty
                ? Center(child: Text(l10n.documentNoMatch))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: matches.length,
                    itemBuilder: (ctx, i) {
                      final page = matches[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${page.number}',
                              style: Theme.of(ctx).textTheme.labelSmall,
                            ),
                            const Divider(),
                            SelectableText(page.text),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
