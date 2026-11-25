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

  /// Offers to read a scan, and says what that means before doing it.
  ///
  /// The confirmation is not ceremony: the result is a guess, it takes seconds
  /// per page on a phone, and a person is entitled to both facts before they
  /// spend the time rather than after.
  Future<void> _offerOptical(File file) async {
    final l10n = AppLocalizations.of(context)!;
    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.documentGuess),
        content: Text(l10n.documentReadingScan),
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
    );
    if (agreed != true || !mounted) return;

    final tessData = await _tessDataParent();
    if (!mounted) return;

    final result = await const OpticalReader().read(
      file,
      tessDataPath: tessData,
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
  /// rather than on the filesystem, so they are copied out once on first use.
  /// Copying 5.5 MB on every scan would be worse than the scan.
  Future<String> _tessDataParent() async {
    final support = await getApplicationSupportDirectory();
    final tessdata = Directory('${support.path}/tessdata');
    final marker = File('${tessdata.path}/.extracted');
    if (await marker.exists()) return support.path;

    await tessdata.create(recursive: true);
    for (final language in OpticalReader.languages) {
      final bytes =
          await rootBundle.load('assets/tessdata/$language.traineddata');
      await File('${tessdata.path}/$language.traineddata')
          .writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    }
    await marker.writeAsString('1', flush: true);
    return support.path;
  }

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
