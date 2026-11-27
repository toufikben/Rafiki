import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/documents/document_ops.dart';
import 'package:rafiq/features/documents/document_reading.dart';

/// The document pipeline with a stubbed model.
///
/// Three behaviours are worth testing and none of them can be provoked with a
/// real model on demand: a reply that cites a page it never saw, a chunk that
/// fails while the rest succeed, and a model that is not there at all.
void main() {
  ReadingPage page(int number, String text) =>
      ReadingPage(number: number, text: text);

  List<ReadingPage> contract() => [
        page(1, 'Employment contract. Employer: Rafiq Ltd.'),
        page(2, 'The monthly salary is 4200 dinars, paid on the first.'),
        page(3, 'The term is five years, renewable by agreement.'),
      ];

  group('asking', () {
    test('a grounded answer keeps the citation the model gave', () async {
      final ops = DocumentOps(
        complete: (prompt) async {
          expect(prompt.instruction, contains('4200'));
          return 'The salary is 4200 dinars (page 2).';
        },
      );

      final answer = await ops.ask(
        question: 'what is the salary',
        pages: contract(),
        arabic: false,
      );

      expect(answer.modelAnswered, isTrue);
      expect(answer.isSourced, isTrue);
      expect(answer.cited, [2]);
      expect(answer.pages, contains(2));
    });

    test('a citation to a page it never saw is not counted', () async {
      // It was given pages 1-3 and cited 47, the classic confabulation.
      final ops = DocumentOps(
        complete: (_) async => 'The salary is mentioned on page 47.',
      );

      final answer = await ops.ask(
        question: 'what is the salary',
        pages: contract(),
        arabic: false,
      );

      expect(answer.text, contains('47'),
          reason: 'the prose is not rewritten: rewriting a quote is worse');
      expect(answer.cited, isEmpty);
      expect(answer.isSourced, isFalse,
          reason: 'the screen must not label it as sourced');
    });

    test('a question with no matching page never reaches the model', () async {
      var calls = 0;
      final ops = DocumentOps(complete: (_) async {
        calls++;
        return 'should not happen';
      });

      final answer = await ops.ask(
        question: 'helicopter maintenance schedule',
        pages: contract(),
        arabic: false,
      );

      expect(calls, 0, reason: 'no page matched, so no tokens are spent');
      expect(answer.modelAnswered, isFalse);
      expect(answer.considered, 3);
    });

    test('a model that returns nothing is reported as not answering', () async {
      final ops = DocumentOps(complete: (_) async => null);
      final answer = await ops.ask(
        question: 'salary',
        pages: contract(),
        arabic: false,
      );

      expect(answer.modelAnswered, isFalse);
      expect(answer.text, isEmpty);
    });

    test('an empty reply is treated as no answer, not as an answer', () async {
      final ops = DocumentOps(complete: (_) async => '   ');
      final answer = await ops.ask(
        question: 'salary',
        pages: contract(),
        arabic: false,
      );
      expect(answer.modelAnswered, isFalse);
    });

    test('dropped pages mark the answer as possibly partial', () async {
      final ops = DocumentOps(
        complete: (_) async => 'Salary is 4200 (page 2).',
      );
      final answer = await ops.ask(
        question: 'salary',
        pages: [
          page(1, 'salary ${'x' * 3000}'),
          page(2, 'salary ${'y' * 3000}'),
        ],
        arabic: false,
      );
      // Both pages exceed the default budget together, so at least one is out.
      expect(answer.isPartial, isTrue);
    });

    test('the prompt is written in the language asked for', () async {
      String? seen;
      final ops = DocumentOps(complete: (prompt) async {
        seen = prompt.instruction;
        return 'الراتب أربعة آلاف (صفحة 2).';
      });

      final answer = await ops.ask(
        question: 'كم الراتب',
        pages: [
          page(1, 'عقد عمل. صاحب العمل: شركة رفيق.'),
          page(2, 'الراتب الشهري أربعة آلاف دينار، يُدفع أول كل شهر.'),
          page(3, 'مدة العقد خمس سنوات.'),
        ],
        arabic: true,
      );

      expect(seen, isNotNull, reason: 'the question must match an Arabic page');
      expect(seen, contains('صفحة'));
      expect(answer.cited, [2]);
    });
  });

  group('summarising', () {
    test('each chunk keeps the pages it came from', () async {
      final ops = DocumentOps(
        complete: (prompt) async {
          expect(prompt.instruction, contains('Pages:'));
          return 'A short summary.';
        },
      );

      final out = await ops.summarise(pages: contract(), arabic: false);

      expect(out.allOk, isTrue);
      expect(out.totalChunks, 1);
      expect(out.text, contains('--- page 1-3 ---'));
    });

    test('a failed chunk is reported, not hidden', () async {
      var n = 0;
      final ops = DocumentOps(complete: (_) async {
        n++;
        return n == 2 ? null : 'summary';
      });

      final out = await ops.summarise(
        pages: List.generate(6, (i) => page(i + 1, 'x' * 1200)),
        arabic: false,
      );

      expect(out.totalChunks, greaterThan(1));
      expect(out.failed, 1);
      expect(out.allOk, isFalse);
      expect(out.anyOk, isTrue, reason: 'the other chunks still produced text');
    });

    test('every chunk failing produces no text and no crash', () async {
      final ops = DocumentOps(complete: (_) async => null);
      final out = await ops.summarise(pages: contract(), arabic: false);
      expect(out.anyOk, isFalse);
      expect(out.text, isEmpty);
    });

    test('an empty document does not call the model', () async {
      var calls = 0;
      final ops = DocumentOps(complete: (_) async {
        calls++;
        return 'x';
      });
      final out = await ops.summarise(pages: const [], arabic: false);
      expect(calls, 0);
      expect(out.totalChunks, 0);
    });
  });

  group('translating', () {
    test('the instruction asks for the markers to be kept', () async {
      late String seen;
      final ops = DocumentOps(complete: (prompt) async {
        seen = prompt.instruction;
        return '--- page 1 ---\ntranslated';
      });

      final out = await ops.translate(pages: contract(), arabic: true);
      expect(seen, contains('--- page N ---'));
      expect(out.anyOk, isTrue);
    });

    test('a translation is given more output room than a summary', () async {
      // Same page, two operations: a translation of it is longer than a
      // summary of it, and asking for the summary's budget truncates it.
      late int summaryTokens;
      late int translateTokens;

      final summariser = DocumentOps(complete: (prompt) async {
        summaryTokens = prompt.maxOutputTokens;
        return 'x';
      });
      final translator = DocumentOps(complete: (prompt) async {
        translateTokens = prompt.maxOutputTokens;
        return 'x';
      });

      await summariser.summarise(pages: contract(), arabic: false);
      await translator.translate(pages: contract(), arabic: false);

      expect(translateTokens, greaterThan(summaryTokens));
    });

    test('the context window grows with the excerpt', () async {
      final windows = <int>[];
      final ops = DocumentOps(complete: (prompt) async {
        windows.add(prompt.contextTokens);
        return 'x';
      });

      await ops.translate(pages: [page(1, 'short')], arabic: false);
      await ops.translate(pages: [page(1, 'x' * 40000)], arabic: false);

      expect(windows.last, greaterThan(windows.first),
          reason: 'a fixed window would truncate the long page silently');
      expect(windows.first, greaterThanOrEqualTo(2048));
    });
  });
}
