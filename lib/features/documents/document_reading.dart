/// Choosing which pages to send a model, and checking what it answered with.
///
/// `PLAN_SCREENSHOTS_AR.md` asked for document Q&A "with page citation", and
/// that phrase is the whole design. An answer about a document that cannot be
/// checked is worse than no answer: a person cannot tell a real finding from a
/// confabulation, so both are worthless. Everything here exists to keep the
/// page number true.
///
/// ## Two jobs, both arithmetic
///
/// 1. **Which pages to send.** A 200-page report does not fit in a 2k-token
///    context, so something has to choose. Choosing by keyword overlap is
///    crude, and it is *the right kind of crude*: it is deterministic, it can
///    be read, and when it picks the wrong page the person can see which pages
///    were considered rather than being told "I couldn't find that".
/// 2. **Whether the answer's citations are real.** The model is told which
///    pages it was given and asked to name them. Then every number it names is
///    checked against that list. A citation to a page it never saw is dropped,
///    not rendered. This is the step that turns "the model said page 47" into
///    "page 47 of the document, which was actually in front of it".
library;

import '../../ai/recall_scorer.dart';

/// One page, as this file needs it: a number and its text.
///
/// Deliberately not [DocumentPage] or [ExtractedPage]. Both storage models
/// carry provenance this arithmetic does not read, and a value type here keeps
/// the selection testable without Isar or a PDF.
class ReadingPage {
  const ReadingPage({required this.number, required this.text});

  /// 1-based, the number printed on the page.
  final int number;
  final String text;

  bool get isEmpty => text.trim().isEmpty;
}

/// A page chosen for the model, with why.
class SelectedPage {
  const SelectedPage({required this.page, required this.score});

  final ReadingPage page;

  /// Fraction of the question's meaningful words that appear on this page,
  /// 0..1. Reported rather than hidden because the UI shows *which* pages were
  /// used: a person reading an answer that cites page 3 of a hundred needs to
  /// be able to check that page 3 was a reasonable place to look.
  final double score;
}

/// The result of choosing pages for a question.
class PageSelection {
  const PageSelection({
    required this.pages,
    required this.considered,
    required this.droppedForBudget,
  });

  final List<SelectedPage> pages;

  /// How many readable pages the document had. Shown when nothing matched, so
  /// "no answer" says "searched 84 pages" instead of leaving the person
  /// wondering whether the app read the file at all.
  final int considered;

  /// Pages that matched but did not fit the character budget. Non-zero means
  /// the answer may be incomplete, and the UI says so.
  final int droppedForBudget;

  bool get found => pages.isNotEmpty;
}

/// Pages of [pages] most likely to answer [question], best first.
///
/// [maxChars] bounds the text handed to the model. Pages are taken whole and
/// in score order, never truncated mid-page: half a page is how a citation
/// ends up pointing at text the model did not fully see.
PageSelection selectPages(
  List<ReadingPage> pages,
  String question, {
  int maxChars = 6000,
  int maxPages = 6,
}) {
  final readable = pages.where((page) => !page.isEmpty).toList(growable: false);
  if (readable.isEmpty) {
    return const PageSelection(pages: [], considered: 0, droppedForBudget: 0);
  }

  final asked = RecallTokenizer.tokens(question);
  if (asked.isEmpty) {
    return PageSelection(
      pages: const [],
      considered: readable.length,
      droppedForBudget: 0,
    );
  }

  // Normalise each page once. `normalize` is the same function recall uses on
  // remembered lines, so a question and a page agree about what a word is —
  // including the Arabic proclitics, which are otherwise the difference
  // between "الراتب" and "راتب" not matching.
  final scored = <SelectedPage>[];
  for (final page in readable) {
    final haystack = RecallTokenizer.tokens(page.text).toSet();
    if (haystack.isEmpty) continue;
    var hits = 0;
    for (final word in asked) {
      if (haystack.contains(word)) hits++;
    }
    if (hits == 0) continue;
    scored.add(SelectedPage(page: page, score: hits / asked.length));
  }

  if (scored.isEmpty) {
    return PageSelection(
      pages: const [],
      considered: readable.length,
      droppedForBudget: 0,
    );
  }

  // Highest score first; ties broken by page order so the same question on the
  // same document always produces the same prompt. A selection that shuffles
  // between runs makes a bad answer impossible to reproduce.
  scored.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    return byScore != 0 ? byScore : a.page.number.compareTo(b.page.number);
  });

  final chosen = <SelectedPage>[];
  var used = 0;
  var dropped = 0;
  for (final candidate in scored) {
    if (chosen.length >= maxPages) {
      dropped++;
      continue;
    }
    final cost = candidate.page.text.length;
    if (used + cost > maxChars) {
      // A single page longer than the whole budget is still sent on its own.
      // Dropping it means the tool fails silently on exactly the documents it
      // is most useful for — a scanned page, a long clause, a whole chapter
      // that arrived as one page — and reports "nothing found" instead.
      if (chosen.isEmpty) {
        chosen.add(candidate);
        used += cost;
        continue;
      }
      dropped++;
      continue;
    }
    chosen.add(candidate);
    used += cost;
  }

  // Restore document order for the prompt: a model reading page 12 before page
  // 4 will describe the document backwards.
  chosen.sort((a, b) => a.page.number.compareTo(b.page.number));

  return PageSelection(
    pages: List.unmodifiable(chosen),
    considered: readable.length,
    droppedForBudget: dropped,
  );
}

/// The blocks a long document is split into for summarising or translating.
///
/// Chunked by page so every chunk can still name its pages afterwards: a
/// summary that loses the page it came from cannot be checked, which defeats
/// the point of summarising a document rather than a paragraph.
class PageChunk {
  const PageChunk({required this.pages, required this.text});

  final List<ReadingPage> pages;

  /// The chunk's text with a marker before each page.
  final String text;

  int get firstPage => pages.first.number;
  int get lastPage => pages.last.number;
}

/// Splits [pages] into chunks of at most [maxChars] characters.
///
/// A single page longer than [maxChars] becomes its own over-budget chunk
/// rather than being cut: the caller decided earlier what a page is, and
/// cutting one here would silently drop the end of it.
List<PageChunk> chunkPages(List<ReadingPage> pages, {int maxChars = 3000}) {
  final chunks = <PageChunk>[];
  var current = <ReadingPage>[];
  var length = 0;

  for (final page in pages) {
    if (page.isEmpty) continue;
    final cost = page.text.length + 40; // marker and separators
    if (current.isNotEmpty && length + cost > maxChars) {
      chunks.add(_build(current));
      current = <ReadingPage>[];
      length = 0;
    }
    current.add(page);
    length += cost;
  }
  if (current.isNotEmpty) chunks.add(_build(current));

  return List.unmodifiable(chunks);
}

PageChunk _build(List<ReadingPage> pages) => PageChunk(
      pages: List.unmodifiable(pages),
      text: pages
          .map((page) => '--- page ${page.number} ---\n${page.text.trim()}')
          .join('\n\n'),
    );

/// Page numbers mentioned in [answer] that are also in [allowed].
///
/// Only numbers the model could actually have seen survive. A citation to page
/// 47 of a six-page excerpt is a hallucinated citation, and rendering it would
/// send the person to a page the model never read.
///
/// Recognises the three forms a model actually produces: "page 12", "صفحة 12",
/// and a bare "12" inside parentheses or after a page marker.
List<int> citedPages(String answer, Iterable<int> allowed) {
  final permitted = allowed.toSet();
  final found = <int>{};
  // Models readily answer in Arabic-Indic digits ("صفحة ٢"); parse those as
  // the same page numbers instead of discarding a real citation.
  final answerText = _asciiDigits(answer);

  // `\b` is not usable on both sides here: Arabic and Latin digits both appear,
  // and the page word may be attached to a proclitic ("بالصفحة").
  final patterns = <RegExp>[
    RegExp(r'(?:page|pages|p\.)\s*(\d{1,4})', caseSensitive: false),
    RegExp(r'صفحة\s*(\d{1,4})'),
    RegExp(r'\((\d{1,4})\)'),
  ];

  for (final pattern in patterns) {
    for (final match in pattern.allMatches(answerText)) {
      final number = int.tryParse(match.group(1)!);
      if (number != null && permitted.contains(number)) found.add(number);
    }
  }

  final ordered = found.toList()..sort();
  return List.unmodifiable(ordered);
}

/// [value] with Arabic-Indic (٠-٩) and extended Arabic-Indic (۰-۹) digits
/// replaced by ASCII digits. Other characters are kept untouched.
String _asciiDigits(String value) {
  var needs = false;
  for (final rune in value.runes) {
    if ((rune >= 0x0660 && rune <= 0x0669) ||
        (rune >= 0x06F0 && rune <= 0x06F9)) {
      needs = true;
      break;
    }
  }
  if (!needs) return value;
  final out = StringBuffer();
  for (final rune in value.runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      out.writeCharCode(0x30 + rune - 0x0660);
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      out.writeCharCode(0x30 + rune - 0x06F0);
    } else {
      out.writeCharCode(rune);
    }
  }
  return out.toString();
}

/// True when [answer] cites at least one page it was allowed to cite.
///
/// Used to decide whether an answer may be shown as sourced. An answer with no
/// valid citation is not thrown away — it may still be useful — but it is not
/// presented as a quotation from the document.
bool hasRealCitation(String answer, Iterable<int> allowed) =>
    citedPages(answer, allowed).isNotEmpty;

/// The instruction that turns a general model into a document reader.
///
/// The rules are short and absolute because small models follow short absolute
/// rules and invent their way around hedged ones. Every rule here exists
/// because its absence produces a specific, known failure:
///
/// - Without "only these pages", the model answers from its training data and
///   the answer is about documents in general rather than this one.
/// - Without "say you did not find it", the model invents a plausible sentence
///   rather than admitting a miss, which is the single most damaging failure
///   for a document tool.
/// - Without "no page number you were not given", the citations are decorative.
String documentAnswerInstruction(
    {required bool arabic, required List<int> pageNumbers}) {
  final list = pageNumbers.join(', ');
  if (arabic) {
    return 'أنت تقرأ مقتطفًا من مستند. الصفحات المتاحة هي: $list.\n'
        'أجب عن السؤال من هذه الصفحات فقط. لا تستخدم أي معرفة من خارجها.\n'
        'اذكر رقم الصفحة بعد كل جملة تستخدمها، هكذا: (صفحة 3).\n'
        'لا تذكر رقم صفحة غير موجود في القائمة أعلاه.\n'
        'إن لم يكن الجواب في هذه الصفحات فقل: لم أجد هذا في الصفحات التي قرأتها. '
        'ولا تخمّن.';
  }
  return 'You are reading an excerpt from a document. Available pages: $list.\n'
      'Answer the question using only these pages. Do not use knowledge from '
      'outside them.\n'
      'After each sentence you take from the document, give its page, like '
      'this: (page 3).\n'
      'Never mention a page number that is not in the list above.\n'
      'If the answer is not in these pages, say: I did not find that in the '
      'pages I read. Do not guess.';
}

/// The instruction for summarising one chunk.
String documentSummaryInstruction({
  required bool arabic,
  required int firstPage,
  required int lastPage,
}) {
  final span = firstPage == lastPage ? '$firstPage' : '$firstPage-$lastPage';
  if (arabic) {
    return 'لخّص النص التالي في ثلاث إلى خمس جمل. '
        'اكتب ما يقوله النص فقط، ولا تضف معلومات من عندك. '
        'الصفحات: $span.';
  }
  return 'Summarise the following text in three to five sentences. '
      'Write only what the text says and add nothing of your own. '
      'Pages: $span.';
}

/// The instruction for translating one chunk.
///
/// The page markers must survive: a translation that loses them cannot be
/// matched to the original, which makes it unusable for the one thing a
/// translation of a document is for — checking what it says.
String documentTranslateInstruction({
  required bool arabic,
  required int firstPage,
  required int lastPage,
}) {
  final span = firstPage == lastPage ? '$firstPage' : '$firstPage-$lastPage';
  if (arabic) {
    return 'ترجم النص التالي إلى العربية. '
        'أبقِ أسطر «--- page N ---» كما هي دون ترجمة. '
        'لا تلخّص ولا تشرح، ترجم فقط. الصفحات: $span.';
  }
  return 'Translate the following text into English. '
      'Keep every "--- page N ---" line exactly as written, untranslated. '
      'Do not summarise and do not explain; translate only. Pages: $span.';
}
