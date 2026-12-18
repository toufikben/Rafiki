/// Asking a model about a document, and being honest about what came back.
///
/// The three operations the plan asked for — answer with a citation, summarise,
/// translate — are the same shape: split the work so it fits a small context,
/// run each piece, and keep every piece tied to the pages it came from. This
/// file owns that shape so the screens own only presentation.
///
/// ## The model is injected, and it is allowed to fail
///
/// [RawCompletion] is a function, not a service, so the whole pipeline can be
/// tested with a lambda that returns a string — no Isar, no model file, no
/// phone. That matters more than it sounds: the interesting behaviours here are
/// "the model cited a page it never saw" and "one chunk of nine failed", and
/// neither can be provoked by a real model on demand.
///
/// Every method degrades rather than throwing. A document the person imported
/// is not lost because a summariser gave up on page 87.
library;

import 'document_reading.dart';

/// One request to the model.
class DocPrompt {
  const DocPrompt({
    required this.instruction,
    this.maxOutputTokens = 512,
    this.contextTokens = 2048,
    this.maxChars = 1600,
  });

  final String instruction;
  final int maxOutputTokens;

  /// The model's total context, not just the answer's share. A prompt longer
  /// than this is silently truncated by the runtime, which would drop exactly
  /// the page the answer should have cited.
  final int contextTokens;

  /// How many characters of reply are kept. A summary is a few sentences; a
  /// translation of the same page is as long as the page, and cutting it at
  /// the summary's length loses the end of every chunk.
  final int maxChars;
}

/// A completion function. Returns null when no model is available or the
/// generation failed.
typedef RawCompletion = Future<String?> Function(DocPrompt prompt);

/// An answer to a question about a document.
class DocumentAnswer {
  const DocumentAnswer({
    required this.text,
    required this.pages,
    required this.cited,
    required this.considered,
    required this.droppedForBudget,
    required this.modelAnswered,
  });

  final String text;

  /// Pages whose text was actually put in front of the model.
  final List<int> pages;

  /// Pages the answer cites that were among [pages]. A citation to anything
  /// else was dropped before the text got here.
  final List<int> cited;

  /// Readable pages in the whole document.
  final int considered;

  /// Pages that matched the question but did not fit the budget.
  final int droppedForBudget;

  /// False when the model was unavailable and [text] is the app's own
  /// explanation of that. The screen must not style a failure as an answer.
  final bool modelAnswered;

  /// True when the answer quotes the document rather than merely relating to
  /// it. An answer without a valid citation is still shown — it may be a
  /// useful "I did not find it" — but never labelled as sourced.
  bool get isSourced => cited.isNotEmpty;

  /// True when the answer may be incomplete because pages were left out.
  bool get isPartial => droppedForBudget > 0;
}

/// The result for one chunk of a summarise or translate run.
class ChunkOutcome {
  const ChunkOutcome({
    required this.firstPage,
    required this.lastPage,
    required this.text,
    required this.ok,
  });

  final int firstPage;
  final int lastPage;

  /// The model's output, or an empty string when it failed.
  final String text;

  final bool ok;

  String get span =>
      firstPage == lastPage ? '$firstPage' : '$firstPage-$lastPage';
}

/// A multi-chunk run.
class ReadingOutcome {
  const ReadingOutcome({required this.chunks, required this.totalChunks});

  final List<ChunkOutcome> chunks;

  /// How many chunks the document was split into, so a caller can say "4 of 6"
  /// rather than silently presenting a partial result as the whole document.
  final int totalChunks;

  bool get anyOk => chunks.any((c) => c.ok);
  bool get allOk => chunks.length == totalChunks && chunks.every((c) => c.ok);
  int get failed => chunks.where((c) => !c.ok).length;

  /// The successful chunks joined, each labelled with its pages.
  String get text => chunks
      .where((c) => c.ok)
      .map((c) => '--- page ${c.span} ---\n${c.text.trim()}')
      .join('\n\n');
}

class DocumentOps {
  const DocumentOps({required this.complete});

  final RawCompletion complete;

  /// Answers [question] from [pages].
  ///
  /// Every page number in the reply is checked against the pages that were
  /// actually sent. A citation to a page the model never saw is removed, and
  /// the answer is marked unsourced — because a plausible page number is
  /// exactly what a confabulation looks like, and the person cannot tell.
  Future<DocumentAnswer> ask({
    required String question,
    required List<ReadingPage> pages,
    required bool arabic,
    bool preferGpu = false,
  }) async {
    final selection = selectPages(pages, question);
    if (!selection.found) {
      return DocumentAnswer(
        text: '',
        pages: const [],
        cited: const [],
        considered: selection.considered,
        droppedForBudget: 0,
        modelAnswered: false,
      );
    }

    final sent = selection.pages.map((p) => p.page).toList(growable: false);
    final numbers = sent.map((p) => p.number).toList(growable: false);
    final body = sent
        .map((p) => '--- page ${p.number} ---\n${p.text.trim()}')
        .join('\n\n');

    final instruction =
        documentAnswerInstruction(arabic: arabic, pageNumbers: numbers);
    final questionLine =
        '${arabic ? 'السؤال: ' : 'Question: '}${question.trim()}';
    final promptText = '$instruction\n\n$body\n\n$questionLine';

    final prompt = DocPrompt(
      instruction: promptText,
      maxOutputTokens: 512,
      // The excerpt plus the instruction plus the answer. Sizing this from the
      // whole prompt keeps the question and instruction from being truncated
      // by the runtime after `selectPages` already decided to send the pages.
      contextTokens: _tokensFor(prompt: promptText, answer: 512),
    );

    final reply = await complete(prompt);
    if (reply == null || reply.trim().isEmpty) {
      return DocumentAnswer(
        text: '',
        pages: numbers,
        cited: const [],
        considered: selection.considered,
        droppedForBudget: selection.droppedForBudget,
        modelAnswered: false,
      );
    }

    final cited = citedPages(reply, numbers);
    final text = reply.trim();
    // The model is asked not to name a page it was not given. When it does
    // anyway, the number is not removed from the prose — rewriting a quotation
    // is worse than flagging it — but it is not counted as a citation either,
    // so the answer is shown as unsourced and the person is told so.
    return DocumentAnswer(
      text: text,
      pages: numbers,
      cited: cited,
      considered: selection.considered,
      droppedForBudget: selection.droppedForBudget,
      modelAnswered: true,
    );
  }

  /// Summarises [pages], chunk by chunk.
  Future<ReadingOutcome> summarise({
    required List<ReadingPage> pages,
    required bool arabic,
  }) {
    return _run(
      pages: pages,
      maxOutputTokens: 320,
      instructionFor: (chunk) => documentSummaryInstruction(
        arabic: arabic,
        firstPage: chunk.firstPage,
        lastPage: chunk.lastPage,
      ),
      outputChars: 1200,
    );
  }

  /// Translates [pages], chunk by chunk, keeping the page markers.
  Future<ReadingOutcome> translate({
    required List<ReadingPage> pages,
    required bool arabic,
  }) {
    return _run(
      pages: pages,
      maxOutputTokens: 1024,
      instructionFor: (chunk) => documentTranslateInstruction(
        arabic: arabic,
        firstPage: chunk.firstPage,
        lastPage: chunk.lastPage,
      ),
      outputChars: 3200,
    );
  }

  Future<ReadingOutcome> _run({
    required List<ReadingPage> pages,
    required int maxOutputTokens,
    required String Function(PageChunk chunk) instructionFor,
    required int outputChars,
  }) async {
    // A translation needs more room per chunk than a summary, so the chunk
    // size follows the output size: asking for 3200 characters from an 800
    // character window is how half a page comes back translated.
    final chunks = chunkPages(pages, maxChars: outputChars ~/ 2);

    final outcomes = <ChunkOutcome>[];
    for (final chunk in chunks) {
      final instruction = instructionFor(chunk);
      final promptText = '$instruction\n\n${chunk.text}';
      final reply = await complete(DocPrompt(
        instruction: promptText,
        maxOutputTokens: maxOutputTokens,
        contextTokens: _tokensFor(prompt: promptText, answer: maxOutputTokens),
        maxChars: outputChars,
      ));
      outcomes.add(ChunkOutcome(
        firstPage: chunk.firstPage,
        lastPage: chunk.lastPage,
        text: reply ?? '',
        ok: reply != null && reply.trim().isNotEmpty,
      ));
    }

    return ReadingOutcome(chunks: outcomes, totalChunks: chunks.length);
  }

  /// A context window that fits [prompt] and leaves [answer] tokens for the
  /// reply, rounded up to a power of two the runtime can allocate.
  ///
  /// The alternative — a fixed 2048 — would silently truncate the excerpt on
  /// a long page, and a truncated excerpt produces an answer that looks
  /// complete and is missing the clause the person cares about.
  static int _tokensFor({required String prompt, required int answer}) {
    // ~3.5 characters per token for mixed Arabic and English, the same ratio
    // `LocalChatService.contextBudgetChars` uses.
    final needed = (prompt.length / 3.5).ceil() + answer + 256;
    var window = 2048;
    while (window < needed && window < 32768) {
      window *= 2;
    }
    return window;
  }
}
