import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'package:flutter/material.dart';

import '../../core/services/file_archive_service.dart';
import '../../l10n/app_localizations.dart';
import '../../services/system_service.dart';
import 'document_archive.dart';
import 'documents_screen.dart';

/// Searching the person's own storage, with the results read on the spot.
///
/// The flow is the whole feature and it is deliberately three steps, because
/// each step is a promise the app has to keep:
///
/// 1. **Grant a folder.** The system picker decides what this app can see.
///    Nothing here can widen that; the app cannot read a folder the person did
///    not choose.
/// 2. **Search a word.** Either the file name, or the file's text — the second
///    one is what people actually want ("which of these is the water bill"),
///    and it is the slow one, so it is a separate switch with a warning.
/// 3. **Add what was found.** Only then is anything stored, and what is stored
///    is the extracted text, not a copy of the file.
class DocumentArchiveScreen extends StatefulWidget {
  const DocumentArchiveScreen({super.key, this.initialQuery = ''});

  /// A word to search for as soon as a folder is granted. The assistant opens
  /// this screen with "ابحث في ملفاتي عن كذا" already filled in.
  final String initialQuery;

  @override
  State<DocumentArchiveScreen> createState() => _DocumentArchiveScreenState();
}

class _DocumentArchiveScreenState extends State<DocumentArchiveScreen> {
  static const _archive = FileArchiveService();
  static const _store = DocumentArchive();

  final TextEditingController _query = TextEditingController();
  List<ArchiveRoot> _roots = const [];
  List<ArchiveHit> _hits = const [];
  bool _searching = false;
  bool _includeText = true;
  bool _loadingRoots = true;
  String? _note;

  /// For the reaction only: the count is what the person wants, the list is
  /// what proves it. Reset on every new search.
  int _added = 0;

  /// True while a note is a failure, so it is shown as one. "Nothing matched" is
  /// an answer, not an error, and colouring it red teaches people to ignore the
  /// red.
  bool _noteIsError = false;

  /// The all-files switch: on only when Android actually granted full access.
  /// Read from the platform rather than from a field saved here, so a search
  /// started from the assistant obeys the same permission the Settings switch
  /// shows.
  bool _fullStorage = false;

  @override
  void initState() {
    super.initState();
    _query.text = widget.initialQuery;
    unawaited(_loadRoots());
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _loadRoots() async {
    List<ArchiveRoot> roots;
    bool full;
    try {
      roots = await _archive.roots();
      full = await _archive.hasAllFilesAccess();
    } catch (_) {
      // The first load is the one that matters: `_loadingRoots` starts true and
      // is what the build uses to swap the whole screen for a spinner. Letting
      // one failed channel call escape would leave the person staring at that
      // spinner with no search field, no folder list and no way out but the
      // back button. Broad on purpose: a missing handler and a refused
      // provider both land here.
      if (!mounted) return;
      setState(() => _loadingRoots = false);
      _setNote(_text.searchFailed, error: true);
      return;
    }
    if (!mounted) return;
    final firstLoad = _loadingRoots;
    final keepNote = _note;
    setState(() {
      _roots = roots;
      _fullStorage = full;
      _loadingRoots = false;
    });
    // `_loadRoots` must not wipe the note the caller just set (a temporary
    // grant, for one). It only ever had a note of its own to show on failure.
    if (keepNote == null && _noteIsError) {
      setState(() {
        _note = null;
        _noteIsError = false;
      });
    }
    // Only on the first load, and only when there is somewhere to look: the
    // assistant opens this screen with the words already in the field, and a
    // blank result would be right — a search that cannot run is not.
    if (firstLoad &&
        _query.text.trim().isNotEmpty &&
        (roots.isNotEmpty || full)) {
      await _runSearch();
    }
  }

  /// Keeps a note and its severity in step.
  ///
  /// One setter rather than a `setState` per call site: the colour and the text
  /// are one decision, and two fields updated separately across nine call sites
  /// is how a red note ends up next to "nothing matched".
  void _setNote(String? message, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _note = message;
      _noteIsError = error;
    });
  }

  Future<void> _addFolder() async {
    if (_searching) return;
    // Busy from the first tap, like every other action: a second tap before
    // the frame rebuilds used to reach the platform while the picker was
    // already opening and turn a working picker into a "failed" note.
    setState(() {
      _searching = true;
      _note = null;
      _noteIsError = false;
    });
    final picked = await _archive.pickFolder();
    if (!mounted) return;
    // Cancelling is silent: the person closed the picker on purpose, and a
    // message about it would be the app arguing with a decision.
    if (picked.problem == ArchiveProblem.unsupported) {
      setState(() => _searching = false);
      _setNote(_text.noArchiveSupport, error: true);
      return;
    }
    if (picked.problem == ArchiveProblem.failed) {
      setState(() => _searching = false);
      _setNote(_text.pickerFailed, error: true);
      return;
    }
    // The folder is usable either way; only the durability differs. Saying so
    // now is what keeps the next launch from looking like the app forgot a
    // folder it promised to keep.
    final root = picked.root;
    if (root != null && !root.persisted) {
      _setNote(_text.temporaryFolder);
    }
    // The new folder is not in `_roots` until the reload answers; keeping the
    // busy flag held stops a search tapped in that window from reading the
    // stale list and claiming there are no folders.
    try {
      await _loadRoots();
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _forget(ArchiveRoot root) async {
    if (_searching) return;
    // Held across the release and the reload: with the flag still clear,
    // a search tapped while the platform call was in flight walked the folder
    // being forgotten and could land its hits after the reload cleared them.
    setState(() => _searching = true);
    try {
      await _archive.forget(root);
    } catch (_) {
      // The grant is still there, but the app could not release it. Saying so
      // is better than a list that keeps showing a folder the person tried to
      // remove with no explanation. The busy flag is released here because
      // nothing else will: the reload below never runs.
      if (!mounted) return;
      setState(() => _searching = false);
      _setNote(_text.searchFailed, error: true);
      return;
    }
    if (!mounted) return;
    // The results came from that folder, so they go before the reload. The
    // reload is what reports a failed folder read, and clearing the note after
    // it used to wipe that error and leave the old list looking current.
    setState(() {
      _hits = const [];
      _note = null;
      _noteIsError = false;
    });
    try {
      await _loadRoots();
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _runSearch() async {
    // The keyboard's search key stays available while a search is running;
    // two overlapping calls would leave whichever answered last on screen,
    // even when it was the older word. One at a time, like every other action.
    if (_searching) return;
    // Claim the busy flag before the first await. The all-files check is a
    // platform round-trip; setting the flag only after it let a second search
    // slip past this guard while the first was still waiting.
    setState(() => _searching = true);
    final query = _query.text.trim();
    // Re-read the permission every time, not once at open: the person can
    // grant or revoke all-files in Settings while this screen sits under
    // another route, and a search that used the old answer would walk folders
    // it is no longer allowed to read — or refuse to walk ones it is.
    final full = await _archive.hasAllFilesAccess();
    if (!mounted) return;
    if (full != _fullStorage) setState(() => _fullStorage = full);
    if (_roots.isEmpty && !_fullStorage) {
      setState(() => _searching = false);
      _setNote(_text.noFoldersYet, error: true);
      return;
    }
    setState(() {
      _note = null;
      _added = 0;
    });
    try {
      final found = await _archive.search(
        query,
        includeText: _includeText,
        fullStorage: _fullStorage,
      );
      if (!mounted) return;
      setState(() {
        _hits = found.hits;
        // A search that hit the walk's cap is not the same answer as a search
        // that looked everywhere: the first says "the file may still be there",
        // and saying "nothing matched" instead would be a lie about the phone's
        // own contents.
        _note = found.truncated
            ? _text.stoppedEarly
            : (found.hits.isEmpty ? _text.nothingFound : null);
        _noteIsError = false;
      });
    } catch (_) {
      // Broad rather than `on PlatformException`: the answer also gets parsed
      // into hits, so a malformed map from a third-party provider arrives here
      // as a different error, and letting that one escape left the spinner
      // running with the busy flag still held.
      if (!mounted) return;
      setState(() => _hits = const []);
      _setNote(_text.searchFailed, error: true);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  /// Adds every visible hit, then reports what actually happened.
  ///
  /// Sequential rather than parallel on purpose: each add parses a file into
  /// memory, and a phone with a few hundred megabytes free dies on three at
  /// once. The count matters more than the speed.
  Future<void> _addAll() async {
    if (_hits.isEmpty || _searching) return;
    setState(() {
      _searching = true;
      _added = 0;
    });
    var added = 0;
    var skipped = 0;
    var already = 0;
    for (final hit in _hits) {
      // One unreadable file in a batch of forty must not abandon the other
      // thirty-nine: the loop counts it as skipped and keeps going, which is
      // also what the summary line at the end says happened.
      ArchiveAddResult result;
      try {
        result = await _store.add(hit);
      } catch (_) {
        // Deliberately not `on PlatformException`: the add also writes to Isar,
        // and a database failure is not a platform failure. Catching one kind
        // left the other escaping the loop with `_searching` still held, which
        // froze the spinner over an otherwise usable list.
        skipped++;
        if (!mounted) return;
        continue;
      }
      if (!mounted) return;
      // A duplicate is not a failure and must never be reported as one. It used
      // to fall into the same counter as an unreadable scan, so a person who
      // added the same folder twice was told two hundred files "have no
      // readable text" — the opposite of what happened.
      switch (result.outcome) {
        case ArchiveAddOutcome.saved:
          added++;
        case ArchiveAddOutcome.duplicate:
          already++;
        case ArchiveAddOutcome.noText:
        case ArchiveAddOutcome.unreadable:
          skipped++;
      }
      // Kept inside the loop as a progress count, and the count is what the
      // row shows while the loop is still running: "3 of 11 added" is the only
      // progress the person gets, so it is updated per file rather than once.
      setState(() => _added = added);
    }
    if (!mounted) return;
    setState(() => _searching = false);
    if (added == 0) {
      if (skipped == 0) {
        // Everything was already there. That is the common outcome on a second
        // run over the same folder, and calling it "nothing was added, no
        // readable text" would send the person looking for a defect in a file
        // that is fine and already readable.
        _setNote(_text.allAlreadyThere(already), error: false);
        return;
      }
      if (already == 0) {
        _setNote(_text.noneAdded, error: true);
        return;
      }
      // A mixture: some were already there, some had no text. Saying only "no
      // readable text" would blame files that were fine and are already in the
      // list; the sentence has to carry both counts.
      _setNote(_text.nothingNew(already, skipped), error: true);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_text.addedCount(added, skipped, already))),
    );
  }

  Future<void> _openHit(ArchiveHit hit) async {
    // The tile's `onTap` is rebuilt away a frame later; a second tap landing
    // before that frame used to start a second add of the same file and race
    // two rows into the library. Same guard as every other action here.
    if (_searching) return;
    setState(() => _searching = true);
    // One try for the whole chain, not one per call: the add touches both the
    // file provider and the database, the read-back touches only the database,
    // and either can fail in a way that is not a `PlatformException`. Only the
    // provider's failure used to be caught, so a store failure escaped with the
    // busy flag still held and left the whole screen disabled.
    try {
      final result = await _store.add(hit);
      final id = result.id;
      // Three different failures used to arrive here as one: an unreadable
      // file, a scan with no text layer, and a file that really was added.
      // Opening the reader on the second one shows a blank page and blames the
      // reader for it, when the truth is that the file has no text to show.
      if (result.outcome == ArchiveAddOutcome.noText) {
        _setNote(_text.scanNoText(hit.name), error: true);
        return;
      }
      if (id == null) {
        _setNote(_text.couldNotRead(hit.name), error: true);
        return;
      }
      // The duplicate path returns an id without writing anything, so the row
      // is read back rather than assumed; a row deleted from another screen
      // while this one was open would otherwise push a reader that opens to
      // nothing.
      final document = await _store.byId(id);
      if (!mounted) return;
      if (document == null) {
        _setNote(_text.couldNotRead(hit.name), error: true);
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DocumentReaderScreen(document: document),
        ),
      );
    } catch (_) {
      // Same reason as the search itself: one file whose provider vanished
      // while the list was on screen must not leave the spinner running
      // forever with the whole list disabled.
      if (!mounted) return;
      _setNote(_text.couldNotRead(hit.name), error: true);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = _text;
    // Built as a lazy list rather than a column of children: with full-storage
    // access a search can return the walk's whole budget, and a `ListView` of
    // thousands of children builds every tile before the first frame. The
    // header stays part of the same scroll view so the field scrolls away with
    // the results, as it always did.
    final header = <Widget>[
      if (!_archive.isSupported) _banner(text.noArchiveSupport),
      _foldersSection(text),
      const SizedBox(height: 16),
      TextField(
        controller: _query,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _runSearch(),
        decoration: InputDecoration(
          labelText: text.queryLabel,
          hintText: text.queryHint,
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: IconButton(
            icon: const Icon(Icons.arrow_forward_rounded),
            tooltip: text.search,
            onPressed: _searching ? null : _runSearch,
          ),
          border: const OutlineInputBorder(),
        ),
      ),
      SwitchListTile(
        value: _includeText,
        onChanged: (value) => setState(() => _includeText = value),
        title: Text(text.includeText),
        subtitle: Text(text.includeTextHelp),
        contentPadding: EdgeInsets.zero,
      ),
      if (_note != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            _note!,
            style: TextStyle(
              color: _noteIsError
                  ? Theme.of(context).colorScheme.error
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      if (_hits.isNotEmpty) ...[
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                _added > 0
                    ? text.addedOf(_added, _hits.length)
                    : text.foundCount(_hits.length),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            TextButton.icon(
              onPressed: _searching ? null : _addAll,
              icon: const Icon(Icons.library_add_rounded),
              label: Text(text.addAll),
            ),
          ],
        ),
      ],
    ];
    return Scaffold(
      appBar: AppBar(title: Text(text.title)),
      body: _loadingRoots
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
              itemCount: header.length + _hits.length,
              itemBuilder: (context, index) => index < header.length
                  ? header[index]
                  : _hitTile(_hits[index - header.length], text),
            ),
      floatingActionButton: _searching
          ? const FloatingActionButton(
              onPressed: null,
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            )
          : null,
    );
  }

  Widget _banner(String message) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          message,
          style:
              TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
        ),
      );

  Widget _foldersSection(_ArchiveText text) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  text.folders,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton.icon(
                onPressed: _searching ? null : _addFolder,
                icon: const Icon(Icons.create_new_folder_rounded),
                label: Text(text.addFolder),
              ),
            ],
          ),
          if (_roots.isEmpty)
            if (_fullStorage)
              // Full access on and no folders added is not a dead end: the
              // search covers shared storage itself, and saying "add a folder"
              // here would point at a step the person does not need.
              Text(text.fullStorageOnly)
            else
              Text(text.noFoldersYet)
          else
            for (final root in _roots)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.folder_rounded),
                title: Text(root.name),
                subtitle: Text(
                  root.uri,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: text.forgetFolder,
                  onPressed: _searching ? null : () => _forget(root),
                ),
              ),
        ],
      );

  Widget _hitTile(ArchiveHit hit, _ArchiveText text) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(
          hit.kind == 'pdf'
              ? Icons.picture_as_pdf_rounded
              : Icons.description_rounded,
        ),
        title: Text(hit.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${hit.kind == 'pdf' ? text.kindPdf : text.kindText} · '
          '${hit.folder.isEmpty ? text.folderRoot : hit.folder} · '
          '${_size(hit.sizeBytes)} · ${_date(hit.modifiedAt)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        // Mirrored by hand: Flutter does not flip icon glyphs in RTL, and a
        // left chevron that points at the leading edge in an Arabic layout
        // reads as "go back" rather than "open".
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Directionality.of(context) == TextDirection.rtl
                  ? Icons.chevron_left_rounded
                  : Icons.chevron_right_rounded,
            ),
            PopupMenuButton<_HitAction>(
              enabled: !_searching,
              tooltip: text.moreActions,
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (action) => _runHitAction(hit, action),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: _HitAction.open,
                  child: Row(
                    children: [
                      const Icon(Icons.open_in_new_rounded),
                      const SizedBox(width: 12),
                      Flexible(child: Text(text.openInApp)),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: _HitAction.share,
                  child: Row(
                    children: [
                      const Icon(Icons.share_rounded),
                      const SizedBox(width: 12),
                      Flexible(child: Text(text.shareFile)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        onTap: _searching ? null : () => _openHit(hit),
      );

  /// Hands a found file to another app — opens it or shares it — without
  /// adding it to the library first.
  ///
  /// This is the one action on the screen that touches the original file:
  /// adding copies the text into the app, sharing and opening leave the file
  /// where it is. A `content://` URI is passed straight through; a `file://`
  /// path is copied to the app cache first, because no other app can be
  /// granted a raw path.
  Future<void> _runHitAction(ArchiveHit hit, _HitAction action) async {
    if (_searching) return;
    setState(() => _searching = true);
    String? raw;
    try {
      raw = await _rawUriFor(hit);
    } on PlatformException {
      raw = null;
    } on MissingPluginException {
      raw = null;
    }
    if (!mounted) return;
    if (raw == null) {
      setState(() => _searching = false);
      _setNote(_text.couldNotRead(hit.name), error: true);
      return;
    }
    // The hand-off crosses into another app; a platform call that throws here
    // used to leave the flag held, and every tile on the screen stayed
    // disabled until it was reopened.
    bool ok = false;
    try {
      ok = action == _HitAction.open
          ? await SystemService.openFile(raw)
          : await SystemService.shareFile(raw);
    } catch (_) {
      ok = false;
    } finally {
      if (mounted) setState(() => _searching = false);
    }
    if (mounted && !ok) _setNote(_text.noAppFor(hit.name), error: true);
  }

  Future<String?> _rawUriFor(ArchiveHit hit) async {
    if (hit.uri.startsWith('content://')) return hit.uri;
    await _pruneHandoffCache();
    final local = await _archive.materialise(hit, name: hit.name);
    if (local == null) return null;
    return Uri.file(local.path).toString();
  }

  /// How long a copy made for "open in another app" / "share" is kept before a
  /// later hand-off prunes it. Long enough for any receiving app to finish
  /// reading, short enough that old PDFs do not fill the app cache.
  static const Duration _handoffCacheAge = Duration(hours: 24);

  /// Removes stale copies under `cache/archive` left by earlier hand-offs.
  ///
  /// The copy cannot be deleted right after `openFile` returns because the
  /// receiving app may still be reading it, and Android may clear the cache
  /// folder at any time anyway — so pruning by age is safe. Best effort: a
  /// cache that will not prune must never block opening a file.
  static Future<void> _pruneHandoffCache() async {
    try {
      final tmp = await getTemporaryDirectory();
      final dir = Directory('${tmp.path}${Platform.pathSeparator}archive');
      if (!await dir.exists()) return;
      final cutoff = DateTime.now().subtract(_handoffCacheAge);
      await for (final entry in dir.list(followLinks: false)) {
        if (entry is! File) continue;
        try {
          final stat = await entry.stat();
          if (stat.modified.isBefore(cutoff)) await entry.delete();
        } catch (_) {}
      }
    } catch (_) {}
  }

  static String _size(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  static String _date(DateTime at) {
    if (at.millisecondsSinceEpoch == 0) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${at.year}-${two(at.month)}-${two(at.day)}';
  }

  _ArchiveText get _text =>
      _ArchiveText(Localizations.localeOf(context).languageCode == 'ar');
}

/// What the menu on a search result can do with the original file.
enum _HitAction { open, share }

/// The strings this screen needs, in the app's two languages.
///
/// Kept beside the screen rather than in the shared ARB: this is the only place
/// that says "read the text of every file", and eight keys for one screen make
/// that file harder to read, not easier. A plain class rather than an
/// extension on [AppLocalizations] because the decision needs a locale and an
/// extension on the generated class has no context to ask.
class _ArchiveText {
  const _ArchiveText(this.ar);

  final bool ar;

  String _pick(String en, String arText) => ar ? arText : en;

  String get title => _pick('Search my files', 'البحث في ملفاتي');
  String get folders => _pick('Folders', 'المجلدات');
  String get addFolder => _pick('Add folder', 'إضافة مجلد');
  String get forgetFolder =>
      _pick('Stop searching this folder', 'إيقاف البحث في هذا المجلد');
  String get noFoldersYet => _pick(
        'No folder yet. Add one, and only that folder is readable.',
        'لا يوجد مجلد بعد. أضف واحداً، ولن يُقرأ سواه.',
      );

  /// Shown when the provider refused a lasting grant: the folder works now,
  /// but the person will have to add it again after a restart.
  String get temporaryFolder => _pick(
        "Added for now: this folder's provider refused a lasting permission, so "
            'you may need to add it again after the app restarts.',
        'أُضيف الآن: رفض مزوّد هذا المجلد منح إذن دائم، لذا قد تحتاج إلى إضافته '
            'مرة أخرى بعد إعادة تشغيل التطبيق.',
      );
  String get fullStorageOnly => _pick(
        'No folder added, and none needed: all-files access is on, so a search '
            'covers every shared folder.',
        'لم تُضف مجلداً، ولا حاجة لذلك: الوصول الكامل مفعّل، فالبحث يشمل كل '
            'المجلدات المشتركة.',
      );
  String get queryLabel =>
      _pick('What are you looking for?', 'عن أي شيء تبحث؟');
  String get queryHint =>
      _pick('water bill, water.pdf', 'فاتورة الماء، water.pdf');
  String get search => _pick('Search', 'بحث');
  String get includeText =>
      _pick('Search inside the files', 'البحث داخل الملفات');
  String get includeTextHelp => _pick(
        'Reads each file to find the word. Slower, and finds files whose name '
            'says nothing.',
        'يقرأ كل ملف ليجد الكلمة. أبطأ، ويجد ملفات لا يدل اسمها عليها.',
      );
  String get addAll => _pick('Add all', 'إضافة الكل');
  String get nothingFound => _pick(
        'Nothing matched in the folders you added.',
        'لا شيء مطابق في المجلدات التي أضفتها.',
      );
  String get stoppedEarly => _pick(
        'The search stopped at its size limit, so some files may not have been '
            'checked. A narrower word, or turning off "search inside", covers '
            'more.',
        'توقّف البحث عند حدّه الأقصى، فقد تكون بعض الملفات لم تُفحص. كلمة أضيق، أو إيقاف '
            '«البحث داخل الملفات»، يغطي أكثر.',
      );
  String get searchFailed => _pick(
        'The search could not finish.',
        'لم يكتمل البحث.',
      );
  String get noneAdded => _pick(
        'Nothing was added. These files have no readable text.',
        'لم تتم إضافة شيء. لا نص مقروء في هذه الملفات.',
      );
  String scanNoText(String name) => _pick(
        '$name has no text inside it yet. Open it from Documents and run the '
            'scan reader, then search again.',
        'لا يوجد نص داخل $name بعد. افتحه من المستندات وشغّل قارئ المسح، ثم ابحث مجدداً.',
      );
  String get noArchiveSupport => _pick(
        'File search needs Android. Nothing else is affected.',
        'البحث في الملفات يحتاج أندرويد. لا يتأثر شيء آخر.',
      );
  String get pickerFailed => _pick(
        'The folder picker could not open. Try again from Settings, then '
            'return here.',
        'تعذّر فتح منتقي المجلدات. أعد المحاولة من الإعدادات ثم عُد إلى هنا.',
      );
  String get folderRoot => _pick('folder root', 'جذر المجلد');
  String get kindPdf => _pick('PDF', 'PDF');
  String get kindText => _pick('Text', 'نص');
  String get moreActions => _pick('More actions', 'المزيد من الإجراءات');
  String get openInApp => _pick('Open in another app', 'فتح في تطبيق آخر');
  String get shareFile => _pick('Share', 'مشاركة');

  String noAppFor(String name) => _pick(
        'Could not hand $name to another app.',
        'تعذّر تمرير $name إلى تطبيق آخر.',
      );

  String foundCount(int n) => _pick('$n found', 'عُثر على $n');

  String addedOf(int added, int total) =>
      _pick('$added of $total added', 'أُضيف $added من $total');

  String addedCount(int added, int skipped, int already) {
    final parts = <String>[
      _pick('Added $added', 'أُضيف $added'),
      if (already > 0) _pick('$already already there', '$already موجود مسبقاً'),
      if (skipped > 0)
        _pick('$skipped with no readable text', '$skipped بلا نص مقروء'),
    ];
    return '${parts.join(_pick(', ', '، '))}.';
  }

  String allAlreadyThere(int total) => _pick(
        'All $total are already in your list.',
        'الملفات $total كلها موجودة في قائمتك بالفعل.',
      );

  String nothingNew(int already, int skipped) => _pick(
        'Nothing new was added: $already already in your list, and $skipped '
            'with no readable text.',
        'لم يُضف جديد: $already موجودة في قائمتك بالفعل، و$skipped بلا نص مقروء.',
      );

  String couldNotRead(String name) => _pick(
        'Could not read $name. If it is a scan, open it in Documents and use '
            'the scan reader.',
        'تعذّرت قراءة $name. إن كان صورة ممسوحة، افتحه من المستندات واستخدم '
            'قارئ المسح.',
      );
}
