import 'package:flutter_test/flutter_test.dart';

import 'package:rafiq/features/documents/document_archive.dart';

/// The archive's reporting contract.
///
/// The defect these guard is not in extraction: it is in what the screen is
/// told afterwards. A second search over the same folder used to report every
/// already-added file as "no readable text", which reads as a broken file
/// rather than a finished job.
void main() {
  group('add outcome carries enough to word it truthfully', () {
    test('only a save is ok, so a duplicate is never counted as added', () {
      for (final outcome in ArchiveAddOutcome.values) {
        expect(
          ArchiveAddResult(outcome).ok,
          outcome == ArchiveAddOutcome.saved,
          reason: '$outcome must not report a file as added',
        );
      }
    });

    test('a duplicate is a separate outcome from an unreadable file', () {
      // The screen words these as opposite outcomes: "already there" versus
      // "has no readable text". One value for both is how a second run over
      // the same folder told the person two hundred files were unreadable.
      expect(
        ArchiveAddOutcome.duplicate,
        isNot(ArchiveAddOutcome.noText),
      );
      expect(
        ArchiveAddOutcome.duplicate,
        isNot(ArchiveAddOutcome.unreadable),
      );
    });

    test('a failure carries the reason, not just the failure', () {
      const result = ArchiveAddResult(
        ArchiveAddOutcome.noText,
        problem: 'unsupported',
      );
      expect(result.problem, 'unsupported');
      expect(result.id, isNull, reason: 'nothing was written');
    });
  });
}
