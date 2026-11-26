import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/models/document.dart';
import '../../core/services/optical_reader.dart';
import '../../l10n/app_localizations.dart';
import 'document_store.dart';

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
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final documents = await _store.all();
    if (!mounted) return;
    setState(() {
      _documents = documents;
      _loading = false;
    });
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
  Future<void> _offerOptical(File file) async {
    final l10n = AppLocalizations.of(context)!;
    final appLanguage = Localizations.localeOf(context).languageCode;
    var selected = OpticalReader.defaultFor(appLanguage);

    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(l10n.documentGuess),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.documentReadingScan),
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

    final tessData = await _tessDataParent(selected);
    if (!mounted) return;

    final result = await const OpticalReader().read(
      file,
      tessDataPath: tessData,
      language: selected,
    );
    if (!mounted) return;

    if (!result.ok) {
      _say(_problemText(l10n, result.problem));
      return;
    }
    final saved = await _store.saveFile(file, result.document!);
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
    final bytes = await rootBundle.load('assets/tessdata/$language.traineddata');
    final path = '${tessdata.path}/$language.traineddata';
    final size = (await File(path).exists()) ? await File(path).length() : -1;
    if (size != bytes.lengthInBytes) {
      await File(path).writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    }

    // Appended, not overwritten: the set of models on disk grows as languages
    // are used, and each line is one model plus the build that wrote it.
    final existing = (await marker.exists())
        ? (await marker.readAsString()).trim()
        : '';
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
    await _store.remove(document.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.documents)),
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
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: _documents.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (ctx, i) {
                    final doc = _documents[i];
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
                        '${l10n.documentPages(doc.pageCount)} · '
                        '${doc.isGuess ? l10n.documentGuess : l10n.documentExact}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline_rounded),
                        tooltip: l10n.documentDelete,
                        onPressed: () => _confirmDelete(doc),
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => DocumentReaderScreen(document: doc),
                        ),
                      ),
                    );
                  },
                ),
    );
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
  String _needle = '';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pages = widget.document.pages;
    final needle = _needle.trim().toLowerCase();
    final matches = needle.isEmpty
        ? pages
        : pages
            .where((page) => page.text.toLowerCase().contains(needle))
            .toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.document.displayTitle),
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
          if (widget.document.isGuess)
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
