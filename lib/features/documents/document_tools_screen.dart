import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/document.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/pet_provider.dart';
import 'document_diff.dart';
import 'document_ops.dart';
import 'document_reading.dart';
import 'document_speech.dart';
import 'document_store.dart';

/// Turns a stored document into the pages the arithmetic works on.
List<ReadingPage> readingPages(Document document) => document.pages
    .map((page) => ReadingPage(number: page.number, text: page.text))
    .toList(growable: false);

/// A completion backed by the app's own local model.
///
/// The two things that matter here are both about honesty: a phone with no
/// model installed returns null rather than an invented answer, and the model's
/// own noise (`<think>` blocks, role prefixes) is stripped before anything is
/// shown as the document's content.
RawCompletion localCompletion(WidgetRef ref) {
  return (DocPrompt prompt) async {
    final notifier = ref.read(petProvider.notifier);
    final pet = ref.read(petProvider);
    return notifier.ai.localChat.readOut(
      instruction: prompt.instruction,
      preferGpu: pet?.preferGpuChat ?? false,
      maxOutputTokens: prompt.maxOutputTokens,
      maxChars: prompt.maxChars,
      contextTokens: prompt.contextTokens,
      // Documents are the long-form case in its purest form: the material is
      // the person's own, it is longer than one turn, and the answer is
      // checkable. Worth a reload; a chat reply is not.
      longForm: true,
    );
  };
}

/// Asks a question about one document and shows where the answer came from.
class DocumentAskScreen extends ConsumerStatefulWidget {
  const DocumentAskScreen({super.key, required this.document});

  final Document document;

  @override
  ConsumerState<DocumentAskScreen> createState() => _DocumentAskScreenState();
}

class _DocumentAskScreenState extends ConsumerState<DocumentAskScreen> {
  final TextEditingController _question = TextEditingController();
  DocumentAnswer? _answer;
  bool _asking = false;
  String? _problem;

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    final text = _question.text.trim();
    if (text.isEmpty || _asking) return;
    final l10n = AppLocalizations.of(context)!;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';

    setState(() {
      _asking = true;
      _problem = null;
      _answer = null;
    });

    try {
      final ops = DocumentOps(complete: localCompletion(ref));
      final answer = await ops.ask(
        question: text,
        pages: readingPages(widget.document),
        arabic: arabic,
      );
      if (!mounted) return;
      setState(() {
        _answer = answer;
        _asking = false;
        // Only a question that reached the model can be blamed on a missing
        // model. When no page matched at all, `answer.pages` is empty and the
        // view shows the searched-pages notice instead of a false model error.
        if (!answer.modelAnswered && answer.pages.isNotEmpty) {
          _problem = l10n.documentNoModel;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _asking = false;
        _problem = l10n.documentToolFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final answer = _answer;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.documentAsk)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _question,
            minLines: 1,
            maxLines: 4,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _ask(),
            decoration: InputDecoration(
              labelText: l10n.documentAskHint,
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: const Icon(Icons.send_rounded),
                tooltip: l10n.documentAsk,
                onPressed: _asking ? null : _ask,
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Said before the answer, not after: a person who knows the model is
          // only reading a few pages understands why the answer may be thin.
          Text(
            l10n.documentAskScope,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          if (_asking)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_problem != null)
            _Notice(
              icon: Icons.info_outline_rounded,
              text: _problem!,
              tone: _NoticeTone.neutral,
            ),
          if (answer != null && answer.modelAnswered) ...[
            _AnswerCard(answer: answer),
          ] else if (answer != null &&
              !answer.modelAnswered &&
              _problem == null)
            _Notice(
              icon: Icons.search_off_rounded,
              text: l10n.documentNothingFound(answer.considered),
              tone: _NoticeTone.neutral,
            ),
        ],
      ),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.answer});

  final DocumentAnswer answer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (answer.isPartial)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _Notice(
              icon: Icons.filter_alt_outlined,
              text: l10n.documentAnswerPartial(answer.droppedForBudget),
              tone: _NoticeTone.warn,
            ),
          ),
        if (!answer.isSourced)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _Notice(
              icon: Icons.report_outlined,
              text: l10n.documentAnswerUnsourced,
              tone: _NoticeTone.warn,
            ),
          ),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SelectableText(
              answer.text,
              style: theme.textTheme.bodyLarge,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (answer.cited.isNotEmpty) ...[
          Text(l10n.documentAnswerPages, style: theme.textTheme.labelMedium),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final page in answer.cited)
                Chip(
                  avatar: const Icon(Icons.description_outlined, size: 16),
                  label: Text(l10n.documentPageNumber(page)),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        Text(
          l10n.documentPagesRead(answer.pages.join('، ')),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

enum _NoticeTone { neutral, warn }

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.text,
    required this.tone,
  });

  final IconData icon;
  final String text;
  final _NoticeTone tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colour = tone == _NoticeTone.warn
        ? scheme.tertiaryContainer
        : scheme.surfaceContainerHighest;
    return Material(
      color: colour,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Summarise or translate, chunk by chunk, with the pages kept visible.
class DocumentRunScreen extends ConsumerStatefulWidget {
  const DocumentRunScreen({
    super.key,
    required this.document,
    required this.translate,
  });

  final Document document;

  /// False for a summary. One screen rather than two because the shape is
  /// identical and the only differences are the instruction and the room the
  /// answer needs.
  final bool translate;

  @override
  ConsumerState<DocumentRunScreen> createState() => _DocumentRunScreenState();
}

class _DocumentRunScreenState extends ConsumerState<DocumentRunScreen> {
  ReadingOutcome? _outcome;
  bool _running = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    // Reading the localizations needs a live inherited context, which is not
    // available until initState has completed; the first frame is soon enough
    // and the run begins right after it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_run());
    });
  }

  Future<void> _run() async {
    final l10n = AppLocalizations.of(context)!;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    setState(() {
      _running = true;
      _problem = null;
    });

    try {
      final ops = DocumentOps(complete: localCompletion(ref));
      final pages = readingPages(widget.document);
      final outcome = widget.translate
          ? await ops.translate(pages: pages, arabic: arabic)
          : await ops.summarise(pages: pages, arabic: arabic);
      if (!mounted) return;
      setState(() {
        _running = false;
        _outcome = outcome;
        if (!outcome.anyOk) _problem = l10n.documentNoModel;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _problem = l10n.documentToolFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final outcome = _outcome;

    return Scaffold(
      appBar: AppBar(
        title: Text(
            widget.translate ? l10n.documentTranslate : l10n.documentSummarize),
        actions: [
          // Reading a summary aloud is the point of a summary for a person
          // cooking, driving or lying down. Same button as the reader, so the
          // language rule and the chunking are identical.
          DocumentSpeakButton(
            text: () => _outcome?.text ?? '',
          ),
        ],
      ),
      body: _running
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_problem != null)
                  _Notice(
                    icon: Icons.info_outline_rounded,
                    text: _problem!,
                    tone: _NoticeTone.neutral,
                  ),
                if (outcome != null && outcome.anyOk) ...[
                  if (!outcome.allOk)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _Notice(
                        icon: Icons.report_outlined,
                        text: l10n.documentPartialRun(
                          outcome.chunks.length - outcome.failed,
                          outcome.totalChunks,
                        ),
                        tone: _NoticeTone.warn,
                      ),
                    ),
                  // Grouped by page so a person can check any sentence against
                  // the page it claims to come from.
                  for (final chunk in outcome.chunks.where((c) => c.ok))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.documentPageRange(chunk.span),
                            style: theme.textTheme.labelMedium,
                          ),
                          const Divider(),
                          SelectableText(chunk.text.trim()),
                        ],
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}

/// Compares this document with another one, line by line.
class DocumentCompareScreen extends StatelessWidget {
  const DocumentCompareScreen({
    super.key,
    required this.older,
    required this.newer,
  });

  final Document older;
  final Document newer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    final diff = diffDocuments(
      readingPages(older)
          .expand((page) => page.text
              .split('\n')
              .map((line) => DiffSourceLine(line, page.number)))
          .toList(growable: false),
      readingPages(newer)
          .expand((page) => page.text
              .split('\n')
              .map((line) => DiffSourceLine(line, page.number)))
          .toList(growable: false),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.documentCompare)),
      body: Column(
        children: [
          Material(
            color: theme.colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      diff.identical
                          ? l10n.documentCompareIdentical
                          : l10n.documentCompareSummary(
                              diff.added, diff.removed),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: diff.lines.length,
              itemBuilder: (ctx, i) {
                final line = diff.lines[i];
                if (line.kind == DiffKind.same) {
                  return Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    child: Text(
                      line.text,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  );
                }
                final added = line.kind == DiffKind.added;
                return Container(
                  color: added
                      ? theme.colorScheme.primaryContainer
                          .withValues(alpha: 0.5)
                      : theme.colorScheme.errorContainer.withValues(alpha: 0.5),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        added ? Icons.add_rounded : Icons.remove_rounded,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Expanded(child: SelectableText(line.text)),
                      if (line.page != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            '${line.page}',
                            style: theme.textTheme.labelSmall,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Picks the other document to compare against.
class DocumentComparePickerScreen extends StatelessWidget {
  const DocumentComparePickerScreen({super.key, required this.current});

  final Document current;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.documentComparePick)),
      body: FutureBuilder<List<Document>>(
        future: const DocumentStore().all(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  l10n.documentToolFailed,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          // The other version is usually the *previous* import of the same
          // file, so the list is newest first and this document is excluded.
          final others = snapshot.data!
              .where((doc) => doc.id != current.id)
              .toList(growable: false);
          if (others.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  l10n.documentCompareNeedTwo,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            itemCount: others.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (ctx, i) {
              final other = others[i];
              return ListTile(
                leading: const Icon(Icons.compare_arrows_rounded),
                title: Text(other.displayTitle),
                subtitle: Text(l10n.documentPages(other.pageCount)),
                onTap: () {
                  // The newer of the two is whichever was imported last, and
                  // the diff is written older-to-newer so "added" means "in
                  // the newer version" and not the other way round.
                  final currentIsOlder =
                      current.importedAt.isBefore(other.importedAt);
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(
                      builder: (_) => DocumentCompareScreen(
                        older: currentIsOlder ? current : other,
                        newer: currentIsOlder ? other : current,
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
