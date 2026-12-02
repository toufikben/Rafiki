import 'dart:io';

import 'package:flutter/foundation.dart';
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
  const PageScanner();

  /// Whether the corrected path might work on this build.
  ///
  /// Only a hint: the real answer is whether [scan] returns a page. It exists so
  /// the UI can word the button honestly on a platform that has no scanner.
  static bool get maybeAvailable => !kIsWeb && Platform.isAndroid;

  /// Scans one page. Returns null when the person cancelled, which is not a
  /// failure and must not be reported as one.
  Future<ScannedPage?> scan() async {
    if (maybeAvailable) {
      final corrected = await _scanCorrected();
      if (corrected != null) return corrected;
    }
    return _scanRaw();
  }

  Future<ScannedPage?> _scanCorrected() async {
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
      if (images == null || images.isEmpty) return null;
      final path = images.first;
      if (path.isEmpty) return null;
      final file = File(path);
      if (!await file.exists()) return null;
      return ScannedPage(file: file, source: ScanSource.corrected);
    } catch (error) {
      // Every reason the scanner can be missing lands here: no Play services,
      // module not downloaded, unsupported device, Beta API change. None of them
      // is worth a dialog; the camera is right there.
      debugPrint('Document scanner unavailable: $error');
      return null;
    } finally {
      try {
        scanner?.close();
      } catch (_) {}
    }
  }

  Future<ScannedPage?> _scanRaw() async {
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
      return null;
    }
    if (shot == null) return null;
    final file = File(shot.path);
    if (!await file.exists()) return null;
    return ScannedPage(file: file, source: ScanSource.raw);
  }
}
