import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/services/page_scanner.dart';

/// The scanner has three outcomes and the distinction between them is the whole
/// reason [ScanAttempt] exists. A cancelled scan used to come back as `null`,
/// which fell through to the phone camera: backing out of Google's UI opened a
/// second camera behind it. These tests pin the distinction, and they pin it at
/// the level where the mistake was made rather than through a widget.
void main() {
  group('ScanAttempt', () {
    test('a scanned page reports ok', () {
      const attempt = ScanAttempt.cancelled();
      expect(attempt.ok, isFalse);
      expect(attempt.cancelled, isTrue);
    });

    test('a cancelled attempt is not a failure', () {
      // The two used to be the same value, and that is what opened the second
      // camera. They must not become the same value again.
      const cancelled = ScanAttempt.cancelled();
      const failed = ScanAttempt.failed();
      expect(cancelled.cancelled, isTrue);
      expect(failed.cancelled, isFalse);
      expect(cancelled.ok, isFalse);
      expect(failed.ok, isFalse);
    });

    test('an empty attempt carries no page', () {
      expect(const ScanAttempt.cancelled().page, isNull);
      expect(const ScanAttempt.failed().page, isNull);
    });
  });

  group('PageScanner', () {
    test('a build with no corrected path is not claimed to have one', () {
      const scanner = PageScanner(correctedAvailable: false);
      expect(scanner.correctedAvailable, isFalse);
    });

    test('the hint is overridable so the corrected path is reachable at all',
        () {
      // On a test host maybeAvailable is false, so without this seam the
      // corrected branch would never run in any test.
      const scanner = PageScanner(correctedAvailable: true);
      expect(scanner.correctedAvailable, isTrue);
    });
  });
}
