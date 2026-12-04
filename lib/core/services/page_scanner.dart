import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:image_picker/image_picker.dart';

/// How a page photograph was obtained.
enum ScanSource {
  /// Google Play services cropped and straightened it. The edges were detected
  /// and the perspective removed, so the page is a rectangle of paper rather
  /// than a trapezoid photographed from an angle.
  corrected,

  /// The phone's own camera, uncorrected. Kept as a named outcome rather than
  /// folded into [corrected], because OCR on a skewed page is measurably worse
  /// and a person is owed the difference if a reading comes back poor.
  raw,
}

/// A page photograph, and how it was taken.
class ScannedPage {
  const ScannedPage({required this.file, required this.source});

  /// The image on disk. Temporary: the caller owns it and must delete it.
  final File file;

  final ScanSource source;
}

/// Why a scan produced no page.
enum ScanStatus {
  /// A page was photographed. [ScanAttempt.page] is not null.
  scanned,

  /// The person pressed back. Not a failure: nothing should be said.
  cancelled,

  /// No scanner and no camera produced anything. Worth telling the person,
  /// because the usual cause is a permission they can grant.
  failed,
}

/// The outcome of asking for a page, with cancellation kept distinct from
/// failure.
///
/// ## Why this is not a nullable [ScannedPage]
///
/// Google's scanner reports a cancel by *throwing* — `Operation cancelled`
/// arrives as a `PlatformException`, indistinguishable in a plain `catch` from
/// the module being missing. Collapsing both into `null` made the person's back
/// gesture fall through to the fallback camera, so cancelling the scanner opened
/// a second camera behind it. Naming the three outcomes is the whole fix.
class ScanAttempt {
  const ScanAttempt._({required this.status, this.page});

  const ScanAttempt.scanned(ScannedPage page)
      : this._(status: ScanStatus.scanned, page: page);

  const ScanAttempt.cancelled() : this._(status: ScanStatus.cancelled);

  const ScanAttempt.failed() : this._(status: ScanStatus.failed);

  final ScanStatus status;
  final ScannedPage? page;

  bool get ok => status == ScanStatus.scanned && page != null;
  bool get cancelled => status == ScanStatus.cancelled;
}

/// Takes a photograph of a page, with perspective correction where possible.
///
/// ## Why ML Kit first and the camera second
///
/// A receipt or a page held in the hand is photographed at an angle, and
/// Tesseract reads a skewed page far worse than a square one: lines run together,
/// the baseline drifts, and on Arabic the diacritics land on the wrong letters.
/// ML Kit's document scanner detects the four corners, removes the perspective
/// and rotates the result upright, which attacks the cause rather than trying to
/// repair the text afterwards.
///
/// ## Why the fallback is not optional
///
/// The scanner UI and its models come from Google Play services. A phone without
/// Play services, a device where the module has not downloaded, and an iPhone
/// all get no scanner at all — the plugin is Android-only and still in Beta. A
/// feature that only works on some phones is a feature that looks broken on the
/// rest, so every failure here falls through to the plain camera and the reading
/// carries [ScanSource.raw] so the app can be honest about what it got.
///
/// ## Why no camera permission is requested for the scanner
///
/// Play services owns that camera. The person photographs the page inside the
/// Google UI and chooses whether to send the result back to this app, so the app
/// never holds the camera itself. The fallback path uses `image_picker`, which
/// does need the permission, and that request belongs to that path.
class PageScanner {
  const PageScanner({this.correctedAvailable});

  /// Override for tests. Null means "ask the platform", which is the only
  /// answer that matters in production; a test host is not Android and would
  /// otherwise never reach the corrected path at all.
  final bool? correctedAvailable;

  /// Whether the corrected path might work on this build.
  ///
  /// Only a hint: the real answer is whether [scan] returns a page. It exists so
  /// the UI can word the button honestly on a platform that has no scanner.
  static bool get maybeAvailable => !kIsWeb && Platform.isAndroid;

  bool get _canCorrect => correctedAvailable ?? maybeAvailable;

  /// Scans one page, saying whether nothing happened because the person
  /// cancelled or because the camera could not be had.
  Future<ScanAttempt> scan() async {
    if (_canCorrect) {
      final corrected = await _scanCorrected();
      // A cancel from Google's UI is final. Falling through to the phone camera
      // here would open a second camera after the person already backed out.
      if (corrected.status != ScanStatus.failed) return corrected;
    }
    return _scanRaw();
  }

  Future<ScanAttempt> _scanCorrected() async {
    DocumentScanner? scanner;
    try {
      scanner = DocumentScanner(
        options: DocumentScannerOptions(
          // JPEG only, one page. A PDF here would be the app's own document
          // format wrapping an image, which is a second thing to go wrong when
          // the next step is OCR on the pixels.
          documentFormats: const {DocumentFormat.jpeg},
          // The filter mode removes shadows and stains, which matters for a
          // receipt photographed under a shop light: a shadow across a digit is
          // an OCR error the app cannot repair.
          mode: ScannerMode.filter,
          pageLimit: 1,
          isGalleryImport: false,
        ),
      );
      final result = await scanner.scanDocument();
      final images = result.images;
      if (images == null || images.isEmpty) {
        return const ScanAttempt.cancelled();
      }
      final path = images.first;
      if (path.isEmpty) return const ScanAttempt.cancelled();
      final file = File(path);
      if (!await file.exists()) return const ScanAttempt.failed();
      return ScanAttempt.scanned(
        ScannedPage(file: file, source: ScanSource.corrected),
      );
    } on PlatformException catch (error) {
      // The plugin signals a cancel by throwing, with this exact message. Every
      // other PlatformException is the scanner being unavailable — no Play
      // services, module not downloaded, Beta API change — which is the one case
      // that should fall through to the phone camera.
      if (error.message == 'Operation cancelled') {
        return const ScanAttempt.cancelled();
      }
      debugPrint('Document scanner unavailable: $error');
      return const ScanAttempt.failed();
    } catch (error) {
      debugPrint('Document scanner unavailable: $error');
      return const ScanAttempt.failed();
    } finally {
      try {
        await scanner?.close();
      } catch (_) {}
    }
  }

  Future<ScanAttempt> _scanRaw() async {
    XFile? shot;
    try {
      shot = await ImagePicker().pickImage(
        source: ImageSource.camera,
        // Bounded on purpose: a 12 MP page is several megabytes of JPEG that
        // Tesseract downsamples anyway, and the phone has to hold the decode.
        maxWidth: 2400,
        imageQuality: 92,
      );
    } catch (error) {
      debugPrint('Camera capture failed: $error');
      return const ScanAttempt.failed();
    }
    // image_picker's null is a real cancel, and it means what it says.
    if (shot == null) return const ScanAttempt.cancelled();
    final file = File(shot.path);
    if (!await file.exists()) return const ScanAttempt.failed();
    return ScanAttempt.scanned(ScannedPage(file: file, source: ScanSource.raw));
  }
}
