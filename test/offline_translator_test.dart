import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:rafiq/core/services/offline_translator.dart';

/// A backend with no phone behind it.
///
/// It records what it was asked, because half the rules under test are about
/// what the translator *does not* ask for: no pack state check when there is
/// nothing to translate, no download without permission, no second download of a
/// pack that is already installed.
class _FakeBackend implements TranslateBackend {
  _FakeBackend({
    Set<String> installed = const {'ar', 'en'},
    this.downloadSucceeds = true,
    this.failOn = const {},
    this.echo = false,
    this.emptyOn = const {},
    this.link = LinkKind.unmetered,
  }) : installed = {...installed};

  final Set<String> installed;
  final bool downloadSucceeds;

  /// What the fake phone is connected through.
  final LinkKind link;

  /// Chunk indexes (0-based) that throw.
  final Set<int> failOn;

  /// Chunk indexes that return an empty string, which is a failure in disguise.
  final Set<int> emptyOn;

  /// Return the input unchanged, the way ML Kit does for a pair it cannot do.
  final bool echo;

  final List<String> packStateCalls = [];
  final List<String> downloadCalls = [];
  final List<String> translateCalls = [];
  int _index = 0;

  @override
  Future<PackState> packState(String code) async {
    packStateCalls.add(code);
    return installed.contains(code) ? PackState.installed : PackState.missing;
  }

  @override
  Future<bool> downloadPack(String code, {required bool wifiOnly}) async {
    downloadCalls.add(code);
    if (!downloadSucceeds) return false;
    installed.add(code);
    return true;
  }

  @override
  Future<LinkKind> linkKind() async => link;

  @override
  Future<String> translate({
    required String text,
    required String from,
    required String to,
  }) async {
    final at = _index++;
    translateCalls.add(text);
    if (failOn.contains(at)) throw StateError('chunk $at failed');
    if (emptyOn.contains(at)) return '';
    if (echo) return text;
    return '[$to] ${text.length}';
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  group('refuses before spending anything', () {
    test('empty input is not sent to a model', () async {
      final backend = _FakeBackend();
      final translator = OfflineTranslator(backend: backend);

      final result = await translator.translate(
        text: '   \n\n  ',
        from: 'en',
        to: 'ar',
      );

      expect(result.status, TranslationStatus.emptyInput);
      expect(backend.translateCalls, isEmpty);
      expect(backend.packStateCalls, isEmpty);
    });

    test(
        'the same language on both sides translates nothing and fetches nothing',
        () async {
      final backend = _FakeBackend(installed: const {});
      final translator = OfflineTranslator(backend: backend);

      final result = await translator.translate(
        text: 'hello',
        from: 'en-GB',
        to: 'en',
      );

      expect(result.status, TranslationStatus.sameLanguage);
      expect(result.text, 'hello');
      expect(backend.downloadCalls, isEmpty);
      // The region subtag must not be what decides this: en-GB and en are the
      // same pack, so the check has to compare primaries.
      expect(backend.packStateCalls, isEmpty);
    });

    test('a language the app does not offer is refused', () async {
      final backend = _FakeBackend();
      final translator = OfflineTranslator(backend: backend);

      final result = await translator.translate(
        text: 'hello',
        from: 'en',
        to: 'sw',
      );

      expect(result.status, TranslationStatus.unsupported);
      expect(backend.translateCalls, isEmpty);
    });

    test('a missing pack is reported, not downloaded, without permission',
        () async {
      final backend = _FakeBackend(installed: const {'en'});
      final translator = OfflineTranslator(backend: backend);

      final result = await translator.translate(
        text: 'hello',
        from: 'en',
        to: 'ar',
      );

      expect(result.status, TranslationStatus.packMissing);
      expect(backend.downloadCalls, isEmpty);
      expect(backend.translateCalls, isEmpty);
      expect(result.downloadedPacks, isEmpty);
    });

    test('a download that fails is its own outcome, not a generic failure',
        () async {
      final backend = _FakeBackend(
        installed: const {'en'},
        downloadSucceeds: false,
      );
      final translator = OfflineTranslator(backend: backend);

      final result = await translator.translate(
        text: 'hello',
        from: 'en',
        to: 'ar',
        allowDownload: true,
      );

      expect(result.status, TranslationStatus.packDownloadFailed);
      expect(backend.translateCalls, isEmpty);
    });

    test('a Wi-Fi-only download on mobile data is waiting, not failed',
        () async {
      // The defect from the phone, photographed: on cellular, Android's
      // DownloadManager does not fail an isWifiRequired request, it queues it in
      // WAITING_FOR_WIFI. The screen said "the download failed, check your
      // connection" every time - to a phone whose connection was fine.
      final backend = _FakeBackend(
        installed: const {'en'},
        downloadSucceeds: false,
        link: LinkKind.metered,
      );
      final translator = OfflineTranslator(backend: backend);

      final result = await translator.translate(
        text: 'hello',
        from: 'en',
        to: 'ar',
        allowDownload: true,
      );

      expect(result.status, TranslationStatus.packNeedsWifi);
      expect(result.needsWifi, isTrue);
      expect(result.status, isNot(TranslationStatus.packDownloadFailed));
    });

    test('a Wi-Fi-only download with no connection at all is a failure',
        () async {
      // Offline is not "waiting for Wi-Fi": there is no network to wait for, and
      // offering to spend mobile data would promise something unavailable.
      final backend = _FakeBackend(
        installed: const {'en'},
        downloadSucceeds: false,
        link: LinkKind.offline,
      );
      final translator = OfflineTranslator(backend: backend);

      final result = await translator.translate(
        text: 'hello',
        from: 'en',
        to: 'ar',
        allowDownload: true,
      );

      expect(result.status, TranslationStatus.packDownloadFailed);
      expect(result.needsWifi, isFalse);
    });

    test('a download allowed on mobile data does not report waiting for Wi-Fi',
        () async {
      // With wifiOnly false the request was never constrained, so a failure is a
      // real failure even on cellular.
      final backend = _FakeBackend(
        installed: const {'en'},
        downloadSucceeds: false,
        link: LinkKind.metered,
      );
      final translator = OfflineTranslator(backend: backend);

      final result = await translator.translate(
        text: 'hello',
        from: 'en',
        to: 'ar',
        allowDownload: true,
        wifiOnly: false,
      );

      expect(result.status, TranslationStatus.packDownloadFailed);
    });
  });

  group('downloads only what is missing, and only with permission', () {
    test('permission downloads the one missing pack and records it', () async {
      final backend = _FakeBackend(installed: const {'en'});
      final translator = OfflineTranslator(backend: backend);

      final result = await translator.translate(
        text: 'hello',
        from: 'en',
        to: 'ar',
        allowDownload: true,
      );

      expect(result.status, TranslationStatus.translated);
      expect(backend.downloadCalls, ['ar']);
      expect(result.downloadedPacks, ['ar']);
    });

    test('an installed pack is not downloaded again', () async {
      final backend = _FakeBackend(installed: const {'en', 'ar'});
      final translator = OfflineTranslator(backend: backend);

      final result = await translator.translate(
        text: 'hello',
        from: 'en',
        to: 'ar',
        allowDownload: true,
      );

      expect(result.status, TranslationStatus.translated);
      expect(backend.downloadCalls, isEmpty);
      expect(result.downloadedPacks, isEmpty);
    });
  });

  group('an echo is not a translation', () {
    test('input returned unchanged is reported as unchanged, not translated',
        () async {
      final backend = _FakeBackend(echo: true);
      final translator = OfflineTranslator(backend: backend);

      final result = await translator.translate(
        text: 'هذه جملة عربية',
        from: 'ar',
        to: 'en',
      );

      expect(result.status, TranslationStatus.unchanged);
      // The text is still handed back so the screen can show what came out, but
      // the status is what stops it being labelled a translation.
      expect(result.text, 'هذه جملة عربية');
      expect(result.status.ok, isFalse);
    });

    test('an echo with different whitespace is still an echo', () async {
      final backend = _EchoWithNewlines();
      final translator = OfflineTranslator(backend: backend);

      final result = await translator.translate(
        text: 'hello world',
        from: 'en',
        to: 'fr',
      );

      expect(result.status, TranslationStatus.unchanged);
    });
  });

  group('chunking keeps one bad paragraph from taking the page', () {
    test('a long text is split on paragraph boundaries', () async {
      final backend = _FakeBackend(installed: const {'en', 'fr'});
      final translator = OfflineTranslator(backend: backend);
      final paragraph = 'x' * 700;
      final text = '$paragraph\n\n$paragraph\n\n$paragraph';

      final result = await translator.translate(
        text: text,
        from: 'en',
        to: 'fr',
      );

      expect(result.chunks, greaterThan(1));
      expect(backend.translateCalls.length, result.chunks);
      expect(result.status, TranslationStatus.translated);
    });

    test('one failing chunk makes the result partial, not whole', () async {
      final backend =
          _FakeBackend(installed: const {'en', 'fr'}, failOn: const {1});
      final translator = OfflineTranslator(backend: backend);
      final paragraph = 'y' * 700;

      final result = await translator.translate(
        text: '$paragraph\n\n$paragraph\n\n$paragraph',
        from: 'en',
        to: 'fr',
      );

      expect(result.status, TranslationStatus.partial);
      expect(result.failedChunks, 1);
      expect(result.okChunks, result.chunks - 1);
      expect(result.status.ok, isFalse);
    });

    test('an empty reply counts as a failure, not as a translated paragraph',
        () async {
      final backend =
          _FakeBackend(installed: const {'en', 'fr'}, emptyOn: const {1});
      final translator = OfflineTranslator(backend: backend);
      final paragraph = 'z' * 700;

      final result = await translator.translate(
        text: '$paragraph\n\n$paragraph\n\n$paragraph',
        from: 'en',
        to: 'fr',
      );

      expect(result.failedChunks, 1);
      expect(result.status, TranslationStatus.partial);
    });

    test('every chunk failing is a failure with the reason kept', () async {
      final backend =
          _FakeBackend(installed: const {'en', 'fr'}, failOn: const {0, 1, 2});
      final translator = OfflineTranslator(backend: backend);
      final paragraph = 'w' * 700;

      final result = await translator.translate(
        text: '$paragraph\n\n$paragraph\n\n$paragraph',
        from: 'en',
        to: 'fr',
      );

      expect(result.status, TranslationStatus.failed);
      expect(result.text, isEmpty);
      expect(result.detail, isNotNull);
    });

    test('a single enormous paragraph is cut rather than sent whole', () async {
      final backend = _FakeBackend(installed: const {'en', 'fr'});
      final translator = OfflineTranslator(backend: backend);
      final words = List.filled(600, 'word').join(' ');

      final result = await translator.translate(
        text: words,
        from: 'en',
        to: 'fr',
      );

      expect(result.chunks, greaterThan(1));
      for (final sent in backend.translateCalls) {
        expect(sent.length, lessThanOrEqualTo(OfflineTranslator.chunkChars));
      }
    });
  });

  group('the offered list is real', () {
    test('every offered code is a distinct primary subtag', () {
      final codes = kTranslationLanguages.map((l) => l.code).toList();
      expect(codes.toSet().length, codes.length);
      for (final code in codes) {
        expect(code.contains('-'), isFalse, reason: code);
        expect(code.length, inInclusiveRange(2, 3), reason: code);
      }
    });

    test('Arabic and English are offered, because the app is', () {
      expect(OfflineTranslator.offers('ar'), isTrue);
      expect(OfflineTranslator.offers('en'), isTrue);
      expect(OfflineTranslator.offers('sw'), isFalse);
    });

    test(
        'every offered code exists in the plugin, so an upgrade cannot ship a dead row',
        () {
      final bcpCodes = TranslateLanguage.values.map((l) => l.bcpCode).toSet();
      for (final language in kTranslationLanguages) {
        expect(
          bcpCodes.contains(language.code),
          isTrue,
          reason: '${language.code} is offered but ML Kit has no pack for it',
        );
      }
    });

    test('labels follow the interface language', () {
      final arabic = kTranslationLanguages.firstWhere((l) => l.code == 'ar');
      expect(arabic.label(arabic: true), 'العربية');
      expect(arabic.label(arabic: false), 'Arabic');
    });
  });
}

/// Returns the input with a newline inserted, the way a model that "translated"
/// by reformatting would.
class _EchoWithNewlines implements TranslateBackend {
  @override
  Future<PackState> packState(String code) async => PackState.installed;

  @override
  Future<bool> downloadPack(String code, {required bool wifiOnly}) async =>
      true;

  @override
  Future<LinkKind> linkKind() async => LinkKind.unmetered;

  @override
  Future<String> translate({
    required String text,
    required String from,
    required String to,
  }) async =>
      text.replaceFirst(' ', '\n');

  @override
  Future<void> dispose() async {}
}
