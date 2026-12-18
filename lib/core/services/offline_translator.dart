/// Translating text with Google's on-device models, and being honest about the
/// one thing that does leave the phone.
///
/// ## The disclosure this file exists to make truthful
///
/// `docs/PLAY_COMPLIANCE.md` says nothing the person writes leaves the device.
/// ML Kit's translator keeps that promise for the *text*: the sentence is
/// translated by a model running on the phone. But the *model itself* is a
/// ~30 MB language pack fetched from Google on demand, and Google's own
/// documentation says so plainly: "Language models are around 30MB, so don't
/// download them unnecessarily, and only download them using Wi-Fi unless the
/// user has specified otherwise."
///
/// So the app cannot say "nothing is downloaded". It can say "your words never
/// leave the phone; the language pack is downloaded once". That sentence is only
/// honest if the download is a decision the person makes, which is why
/// [translate] takes [allowDownload] and refuses to fetch a pack without it.
/// `OnDeviceTranslator.translateText` downloads automatically when a pack is
/// missing, so the check has to happen *before* that call, not after.
///
/// ## Why the backend is injected
///
/// The rules worth testing here are not about translation quality: no test on a
/// host machine can judge that. They are about the edges: the same language on
/// both sides (nothing to do, and no 30 MB spent finding out), a pack that is
/// absent (ask first), a model that returns its input unchanged (ML Kit does
/// this when it cannot help, and showing the input as the translation is a lie
/// the person cannot see), and one chunk of nine failing (report partial, do not
/// present it as whole). All of those are reachable with a fake backend and
/// unreachable with a real one.
library;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

/// How a translation attempt ended.
///
/// Every value that is not [translated] is a sentence the screen is allowed to
/// show. Collapsing them into "failed" would force the UI to guess whether the
/// answer is "nothing to do" or "a download is waiting for you", and those need
/// different words.
enum TranslationStatus {
  /// Every chunk came back changed. [TranslationResult.text] is the answer.
  translated,

  /// Some chunks failed. [TranslationResult.text] is what succeeded, and the
  /// screen must say how much is missing rather than present a fragment as whole.
  partial,

  /// The model returned the input unchanged. ML Kit does this when it has no
  /// model for the pair or cannot handle the text; either way the person is
  /// told instead of being shown their own words as a translation.
  unchanged,

  /// Source and target are the same language. Nothing was translated and no
  /// pack was touched.
  sameLanguage,

  /// Nothing but whitespace was given. Not worth a model.
  emptyInput,

  /// One of the codes is not a language ML Kit translates.
  unsupported,

  /// A pack is absent and the person has not agreed to download it.
  packMissing,

  /// The person agreed, and the download still failed, usually for want of a
  /// network.
  packDownloadFailed,

  /// The person agreed, and the platform is holding the download until Wi-Fi
  /// appears.
  ///
  /// This is not a failure, and saying "the download failed" to someone on
  /// mobile data is both wrong and unhelpful: it sends them to check a
  /// connection that is working. Android's `DownloadManager` is configured with
  /// `isWifiRequired`, so on cellular the request sits in `WAITING_FOR_WIFI`
  /// indefinitely rather than failing. The screen needs that state named, so the
  /// person is told to allow mobile data or wait for Wi-Fi, not to hunt for a
  /// fault.
  packNeedsWifi,

  /// The platform threw. [TranslationResult.detail] carries the reason.
  failed;

  /// True only when the whole input was translated.
  bool get ok => this == TranslationStatus.translated;
}

/// What a language pack's state is on this device.
enum PackState {
  installed,
  missing,

  /// The platform could not be asked: no Play services, not Android, or the
  /// plugin is absent. Distinct from [missing] because the remedy differs.
  unknown,
}

/// What the phone is connected through, as far as a pack download cares.
enum LinkKind {
  /// Wi-Fi or ethernet: a Wi-Fi-only download runs immediately.
  unmetered,

  /// Cellular. A Wi-Fi-only download waits; an unconstrained one does not.
  metered,

  /// No usable connection at all.
  offline,

  /// Could not be determined: an old plugin, a platform that will not answer, or
  /// a VPN the plugin cannot classify. Treated as "may be holding a Wi-Fi-only
  /// download", because offering the data option costs a dialog at worst, while
  /// hiding it strands someone on cellular with no way forward.
  unknown;

  /// True when a Wi-Fi-only download would start right now.
  bool get startsWithWifiOnly => this == unmetered;

  /// True when a Wi-Fi-only download is held rather than started.
  ///
  /// Cellular obviously holds it. [unknown] is treated as holding too: the
  /// plugin can fail to answer on some devices, and offering the data option
  /// costs one dialog, while hiding it strands a person on cellular with no way
  /// forward. [offline] is deliberately excluded - there is no network to
  /// download over, so "waiting for Wi-Fi" would be the wrong advice.
  bool get blocksWifiOnlyDownload => this == metered || this == unknown;
}

/// One translated (or refused) request.
class TranslationResult {
  const TranslationResult({
    required this.status,
    this.text = '',
    required this.from,
    required this.to,
    this.chunks = 0,
    this.failedChunks = 0,
    this.downloadedPacks = const <String>[],
    this.detail,
  });

  final TranslationStatus status;

  /// The translated text. For [TranslationStatus.partial] it is the chunks that
  /// did succeed, in order, and is therefore shorter than the input on purpose.
  final String text;

  final String from;
  final String to;

  /// How many chunks the input was split into, and how many of them failed.
  final int chunks;
  final int failedChunks;

  /// Packs this request actually downloaded. Empty when nothing was fetched,
  /// which is the normal case after the first use.
  final List<String> downloadedPacks;

  /// True when the request stopped because a pack download is waiting for
  /// Wi-Fi, as distinct from failing. Lets the screen offer "download on mobile
  /// data" without having to re-run `translate` to find out why.
  bool get needsWifi => status == TranslationStatus.packNeedsWifi;

  /// The platform's complaint, kept for the diagnostics screen only.
  final String? detail;

  /// A caller that wants to say "3 of 4 parts translated" without recomputing.
  int get okChunks => chunks - failedChunks;
}

/// A language the translator offers, with the names the picker shows.
class TranslationLanguage {
  const TranslationLanguage(this.code, this.nativeName, this.englishName);

  final String code;
  final String nativeName;
  final String englishName;

  String label({required bool arabic}) => arabic ? nativeName : englishName;
}

/// The languages offered, and why this list and not Google's fifty.
///
/// Every code here is checked against the plugin's own enum by a test, so a
/// plugin upgrade that drops one fails the build rather than shipping a picker
/// row that throws. The list is deliberately short: each pair is a pack a person
/// may download, and offering fifty invites downloading fifty.
const List<TranslationLanguage> kTranslationLanguages = [
  TranslationLanguage('ar', 'العربية', 'Arabic'),
  TranslationLanguage('en', 'English', 'English'),
  TranslationLanguage('fr', 'Français', 'French'),
  TranslationLanguage('es', 'Español', 'Spanish'),
  TranslationLanguage('de', 'Deutsch', 'German'),
  TranslationLanguage('tr', 'Türkçe', 'Turkish'),
  TranslationLanguage('ur', 'اردو', 'Urdu'),
  TranslationLanguage('fa', 'فارسی', 'Persian'),
  TranslationLanguage('hi', 'हिन्दी', 'Hindi'),
  TranslationLanguage('ru', 'Русский', 'Russian'),
  TranslationLanguage('it', 'Italiano', 'Italian'),
  TranslationLanguage('pt', 'Português', 'Portuguese'),
  TranslationLanguage('zh', '中文', 'Chinese'),
  TranslationLanguage('ja', '日本語', 'Japanese'),
  TranslationLanguage('ko', '한국어', 'Korean'),
];

/// The platform translation, behind an interface so the rules above it can run
/// with no phone attached.
abstract class TranslateBackend {
  /// Whether [code]'s pack is on the device. Never downloads.
  Future<PackState> packState(String code);

  /// Fetches [code]'s pack. Returns true when it is installed afterwards.
  Future<bool> downloadPack(String code, {required bool wifiOnly});

  /// What the device is connected to right now.
  ///
  /// Needed because a Wi-Fi-only download on cellular does not fail: it waits.
  /// Telling the two apart is what lets the app say "allow mobile data" instead
  /// of "check your connection" to a phone whose connection is fine.
  Future<LinkKind> linkKind() async => LinkKind.unknown;

  /// Translates [text] from [from] to [to]. Throws on platform failure.
  ///
  /// Implementations must not fetch packs: the caller has already decided.
  Future<String> translate({
    required String text,
    required String from,
    required String to,
  });

  Future<void> dispose();
}

/// The plugin's language for [code], or null when it has none.
///
/// Written as a loop rather than using the extension's `fromRawValue`: that is a
/// static member of an extension, which Dart only exposes through the
/// extension's own name, and the instance getter is the stable surface anyway.
TranslateLanguage? _languageFor(String code) {
  for (final language in TranslateLanguage.values) {
    if (language.bcpCode == code) return language;
  }
  return null;
}

/// The real translator: ML Kit through the plugin.
///
/// Android only, because the plugin is. `packState` answers [PackState.unknown]
/// elsewhere instead of throwing, so the screen can word its button honestly
/// rather than failing at the first tap.
class MlKitTranslateBackend implements TranslateBackend {
  OnDeviceTranslator? _active;
  String? _activeKey;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<PackState> packState(String code) async {
    if (!_supported) return PackState.unknown;
    final language = _languageFor(code);
    if (language == null) return PackState.unknown;
    try {
      final installed = await OnDeviceTranslatorModelManager()
          .isModelDownloaded(language.bcpCode);
      return installed ? PackState.installed : PackState.missing;
    } catch (error) {
      debugPrint('Translate: could not read pack state for $code: $error');
      return PackState.unknown;
    }
  }

  @override
  Future<bool> downloadPack(String code, {required bool wifiOnly}) async {
    if (!_supported) return false;
    final language = _languageFor(code);
    if (language == null) return false;
    try {
      // ML Kit's downloadModel has no timeout of its own. With no connection it
      // never completes and never fails, so the caller waits forever with no
      // way to tell a stalled download from a slow one. Two minutes is far past
      // a 30 MB fetch on any usable connection, and returning false turns the
      // stall into the sentence the screen already knows how to show.
      //
      // The wait is longer when the request is held for Wi-Fi: Android does not
      // fail that download, it queues it in WAITING_FOR_WIFI until an unmetered
      // network appears. A shorter timeout would turn "plug into Wi-Fi" into a
      // false failure, so it gets the full window.
      //
      // A consented metered download gets ten minutes (changed 2026-12-11):
      // on the test phone's 4G link two ~30 MB packs did not finish inside
      // two minutes each, twice, even after the person explicitly approved
      // mobile data - so every translation attempt ended in a false
      // "could not be downloaded" while the connection was fine.
      final limit =
          wifiOnly ? const Duration(minutes: 2) : const Duration(minutes: 10);
      return await OnDeviceTranslatorModelManager()
          .downloadModel(language.bcpCode, isWifiRequired: wifiOnly)
          .timeout(limit)
          .catchError((Object error) {
        debugPrint('Translate: pack download gave up for $code: $error');
        return false;
      });
    } catch (error) {
      debugPrint('Translate: pack download failed for $code: $error');
      return false;
    }
  }

  @override
  Future<LinkKind> linkKind() async {
    if (!_supported) return LinkKind.unknown;
    try {
      final results = await Connectivity().checkConnectivity();
      if (results.isEmpty) return LinkKind.offline;
      if (results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet)) {
        return LinkKind.unmetered;
      }
      if (results.contains(ConnectivityResult.mobile)) return LinkKind.metered;
      // A VPN on cellular still bills the person's data, and the plugin may
      // report only `vpn` there: classify it as unknown so a held Wi-Fi-only
      // download still offers the mobile-data option instead of looking like
      // a failed connection.
      if (results.contains(ConnectivityResult.vpn)) return LinkKind.unknown;
      if (results.contains(ConnectivityResult.none)) return LinkKind.offline;
      return LinkKind.unknown;
    } catch (error) {
      debugPrint('Translate: could not read the link kind: $error');
      return LinkKind.unknown;
    }
  }

  @override
  Future<String> translate({
    required String text,
    required String from,
    required String to,
  }) async {
    final source = _languageFor(from);
    final target = _languageFor(to);
    if (source == null || target == null) {
      throw StateError('No ML Kit language for $from -> $to');
    }
    final key = '$from>$to';
    if (_active == null || _activeKey != key) {
      await _active?.close();
      _active =
          OnDeviceTranslator(sourceLanguage: source, targetLanguage: target);
      _activeKey = key;
    }
    return _active!.translateText(text);
  }

  @override
  Future<void> dispose() async {
    final translator = _active;
    _active = null;
    _activeKey = null;
    if (translator != null) {
      try {
        await translator.close();
      } catch (_) {}
    }
  }
}

/// Translating text on the device, with the pack download kept as a decision.
class OfflineTranslator {
  OfflineTranslator({TranslateBackend? backend})
      : _backend = backend ?? MlKitTranslateBackend();

  final TranslateBackend _backend;

  /// Chunk size. ML Kit copes with a few thousand characters, but a long page
  /// sent as one string fails as a unit; splitting on paragraph boundaries keeps
  /// one bad paragraph from taking the rest of the page with it.
  static const int chunkChars = 1200;

  /// Whether this build can translate at all, for wording a button.
  static bool get maybeAvailable =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Whether the app offers [code].
  static bool offers(String code) =>
      kTranslationLanguages.any((language) => language.code == code);

  /// The pack state for [code], or [PackState.unknown] when the platform cannot
  /// answer.
  Future<PackState> packState(String code) => _backend.packState(code);

  /// Downloads [code]'s pack. Separate from [translate] so a screen can offer
  /// the download as its own action, with its own "about 30 MB" line.
  Future<bool> downloadPack(String code, {bool wifiOnly = true}) =>
      _backend.downloadPack(code, wifiOnly: wifiOnly);

  /// What the phone is connected through, for wording the data option.
  Future<LinkKind> linkKind() => _backend.linkKind();

  /// Translates [text] from [from] to [to].
  ///
  /// Does not fetch a pack unless [allowDownload] is true. Google's plugin would
  /// fetch one on the first `translateText`, which is why the check lives here:
  /// a download the person did not agree to is exactly the thing
  /// `PLAY_COMPLIANCE.md` promises does not happen.
  Future<TranslationResult> translate({
    required String text,
    required String from,
    required String to,
    bool allowDownload = false,
    bool wifiOnly = true,
  }) async {
    final source = primarySubtag(from);
    final target = primarySubtag(to);

    if (text.trim().isEmpty) {
      return TranslationResult(
        status: TranslationStatus.emptyInput,
        from: source,
        to: target,
      );
    }
    if (!offers(source) || !offers(target)) {
      return TranslationResult(
        status: TranslationStatus.unsupported,
        from: source,
        to: target,
        detail: 'Not an offered language: $source -> $target',
      );
    }
    if (source == target) {
      // Nothing to do, and no reason to spend 30 MB discovering it.
      return TranslationResult(
        status: TranslationStatus.sameLanguage,
        text: text,
        from: source,
        to: target,
      );
    }

    final downloaded = <String>[];
    for (final code in {source, target}) {
      final state = await _backend.packState(code);
      if (state == PackState.installed) continue;
      if (!allowDownload) {
        return TranslationResult(
          status: TranslationStatus.packMissing,
          from: source,
          to: target,
          downloadedPacks: List.unmodifiable(downloaded),
          detail: 'Pack state for $code was $state',
        );
      }
      final ok = await _backend.downloadPack(code, wifiOnly: wifiOnly);
      if (!ok) {
        // A Wi-Fi-only download does not fail on cellular - Android queues it in
        // WAITING_FOR_WIFI and it sits there until the two-minute timeout. The
        // person then sees "the download failed, check your connection" while
        // their connection is perfectly good, which is the worst kind of error:
        // true-sounding and wrong. Asking the link turns that into an actionable
        // sentence and an offer to spend their data.
        final link = await _backend.linkKind();
        final waitingForWifi = wifiOnly && link.blocksWifiOnlyDownload;
        return TranslationResult(
          status: waitingForWifi
              ? TranslationStatus.packNeedsWifi
              : TranslationStatus.packDownloadFailed,
          from: source,
          to: target,
          downloadedPacks: List.unmodifiable(downloaded),
          detail: 'Download of $code returned false (link: ${link.name})',
        );
      }
      downloaded.add(code);
    }

    final pieces = splitForTranslation(text);
    final done = <String>[];
    var failed = 0;
    String? detail;
    for (final piece in pieces) {
      try {
        final out = await _backend.translate(
          text: piece,
          from: source,
          to: target,
        );
        if (out.trim().isEmpty) {
          // An empty reply is a failure that looks like success. Counting it as
          // translated would drop the paragraph from the answer silently.
          failed++;
        } else {
          done.add(out);
        }
      } catch (error) {
        failed++;
        detail ??= '$error';
        debugPrint('Translate: chunk failed: $error');
      }
    }

    if (done.isEmpty) {
      return TranslationResult(
        status: TranslationStatus.failed,
        from: source,
        to: target,
        chunks: pieces.length,
        failedChunks: failed,
        downloadedPacks: List.unmodifiable(downloaded),
        detail: detail,
      );
    }

    final joined = done.join('\n\n');
    // ML Kit returns the input verbatim when it cannot translate: an unknown
    // pair, a script it has no model for. That is not a translation, and showing
    // it as one is a lie the person has no way to detect.
    if (failed == 0 && _looksUntouched(joined, text)) {
      return TranslationResult(
        status: TranslationStatus.unchanged,
        text: joined,
        from: source,
        to: target,
        chunks: pieces.length,
        downloadedPacks: List.unmodifiable(downloaded),
      );
    }

    return TranslationResult(
      status: failed == 0
          ? TranslationStatus.translated
          : TranslationStatus.partial,
      text: joined,
      from: source,
      to: target,
      chunks: pieces.length,
      failedChunks: failed,
      downloadedPacks: List.unmodifiable(downloaded),
      detail: detail,
    );
  }

  Future<void> dispose() => _backend.dispose();

  /// Splits on blank lines, then hard-splits anything still over [chunkChars].
  ///
  /// A paragraph boundary is the best seam: it never cuts a sentence, and a
  /// paragraph is a unit that either translates or does not. A single paragraph
  /// longer than the limit is cut at a space near the limit, because sending it
  /// whole would fail the whole thing.
  ///
  /// Public for the test that pins the seam size; it is still an implementation
  /// detail of [translate] and nothing else should call it.
  @visibleForTesting
  static List<String> splitForTranslation(String text) {
    final paragraphs = text
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList(growable: false);
    if (paragraphs.isEmpty) return const [];

    final chunks = <String>[];
    final buffer = StringBuffer();

    void flush() {
      final value = buffer.toString().trim();
      if (value.isNotEmpty) chunks.add(value);
      buffer.clear();
    }

    for (final paragraph in paragraphs) {
      if (paragraph.length > chunkChars) {
        flush();
        chunks.addAll(_hardSplit(paragraph));
        continue;
      }
      if (buffer.isNotEmpty &&
          buffer.length + paragraph.length + 2 > chunkChars) {
        flush();
      }
      if (buffer.isNotEmpty) buffer.write('\n\n');
      buffer.write(paragraph);
    }
    flush();
    return List.unmodifiable(chunks);
  }

  static List<String> _hardSplit(String paragraph) {
    final pieces = <String>[];
    var start = 0;
    while (start < paragraph.length) {
      var end = start + chunkChars;
      if (end >= paragraph.length) {
        pieces.add(paragraph.substring(start).trim());
        break;
      }
      // A word boundary within the last half of the window; a space in the
      // middle of a word is worse than a slightly short chunk.
      final space = paragraph.lastIndexOf(' ', end);
      if (space > start + chunkChars ~/ 2) end = space;
      pieces.add(paragraph.substring(start, end).trim());
      start = end;
    }
    return pieces.where((p) => p.isNotEmpty).toList(growable: false);
  }

  /// True when the "translation" is the input with its whitespace normalised.
  ///
  /// Compared case-insensitively on collapsed whitespace, because a model that
  /// echoed the sentence back with a different line break has still not
  /// translated it.
  static bool _looksUntouched(String translated, String original) {
    String squash(String value) =>
        value.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    return squash(translated) == squash(original);
  }

  /// `ar-SA` and `ar` are the same language to ML Kit, which keys packs by the
  /// bare subtag. Exposed because the screen needs the same comparison to avoid
  /// offering a translation from a language into itself.
  static String primarySubtag(String tag) {
    final trimmed = tag.trim().replaceAll('_', '-');
    final cut = trimmed.indexOf('-');
    return cut < 0 ? trimmed : trimmed.substring(0, cut);
  }
}
