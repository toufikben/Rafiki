import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/letter_store.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';

/// `N-09`: letters the pet wrote and kept for 30 days.
///
/// The seal is not a game mechanic or a paywall. A letter written today about
/// a hard thing is not the same letter after a month has passed, and showing a
/// child their own hard day the moment they said it is not comfort. The date is
/// shown openly; there is no way to hurry it and nothing to buy.
class LettersScreen extends ConsumerStatefulWidget {
  const LettersScreen({super.key, this.store});

  /// Test seam: a letter store with a pinned file, so the screen can be checked
  /// without touching the app's documents directory.
  final LetterStore? store;

  @override
  ConsumerState<LettersScreen> createState() => _LettersScreenState();
}

class _LettersScreenState extends ConsumerState<LettersScreen> {
  late final LetterStore _store = widget.store ?? LetterStore();

  @override
  void initState() {
    super.initState();
    unawaited(_store.load().then((_) {
      if (mounted) setState(() {});
    }));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final now = DateTime.now();
    final letters = _store.letters.reversed.toList();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.lettersTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Text(
              l10n.lettersIntro,
              style: TextStyle(
                height: 1.5,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (letters.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
                child: Text(
                  l10n.lettersEmpty,
                  textAlign: TextAlign.center,
                  style: const TextStyle(height: 1.5),
                ),
              )
            else
              for (final letter in letters)
                _LetterCard(letter: letter, now: now, l10n: l10n),
          ],
        ),
      ),
    );
  }
}

class _LetterCard extends StatelessWidget {
  const _LetterCard({
    required this.letter,
    required this.now,
    required this.l10n,
  });

  final PetLetter letter;
  final DateTime now;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sealed = letter.isSealed(now);
    // Rounded up: a letter that opens in two hours is one day away, not zero.
    // `inDays` truncates, so a sealed letter would otherwise read "0 days".
    final msLeft = letter.opensAt.difference(now).inMilliseconds;
    final daysLeft = msLeft <= 0 ? 0 : (msLeft + 86399999) ~/ 86400000;
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  sealed ? Icons.lock_outline : Icons.mail_outline,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.lettersWrittenOn(_date(letter.writtenAt)),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (sealed)
              Text(
                l10n.lettersSealed(daysLeft < 0 ? 0 : daysLeft),
                style: TextStyle(
                  height: 1.5,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              SelectableText(
                letter.body,
                style: const TextStyle(height: 1.6),
              ),
          ],
        ),
      ),
    );
  }

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}
