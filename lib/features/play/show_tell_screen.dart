import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import 'show_tell_store.dart';

/// `N-13`: the child takes a picture and tells the pet what it shows.
///
/// ## The honest boundary
///
/// The app has no vision model. The pet does not look at the pixels and never
/// claims to. The child picks a word for the photo from a fixed set, and the
/// pet says one fixed sentence about that word. A model that guessed "a dog!"
/// from a blurry photo would be worse than useless to a child who takes labels
/// literally; a word the child chose is something the pet can safely repeat.
///
/// The file stays on the device. There is no upload path, no account and no
/// share sheet - those would turn a private moment into a public one.
class ShowTellScreen extends StatefulWidget {
  const ShowTellScreen({super.key, this.store, this.picker, this.preview});

  /// Test seams: a pinned store, a picker that needs no camera, and a preview
  /// builder. Real `Image.file` decoding never completes under `fake_async`,
  /// so a widget test must be able to replace just the picture, not the page.
  final ShowTellStore? store;
  final ImagePicker? picker;
  final Widget Function(File file)? preview;

  @override
  State<ShowTellScreen> createState() => _ShowTellScreenState();
}

class _ShowTellScreenState extends State<ShowTellScreen> {
  late final ShowTellStore _store = widget.store ?? ShowTellStore();
  late final ImagePicker _picker = widget.picker ?? ImagePicker();
  String? _path;
  String? _caption;
  bool _saving = false;

  /// True once the current photo has been filed. Reset by [_take], so a new
  /// picture can be filed again.
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    unawaited(_store.load().then((_) {
      if (mounted) setState(() {});
    }));
  }

  Future<void> _take() async {
    final picked = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 80,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _path = picked.path;
      _caption = null;
      _saved = false;
    });
  }

  Future<void> _save(String caption) async {
    final path = _path;
    if (path == null || _saving || _saved) return;
    setState(() {
      _caption = caption;
      _saving = true;
    });
    await _store
        .add(ShowTellEntry(path: path, caption: caption, at: DateTime.now()));
    if (!mounted) return;
    // Filed once. The photo and the pet's reply stay on screen, but the chips
    // are done: otherwise the same picture could be filed again under a
    // different word and the "pictures you showed" list filled with copies.
    setState(() {
      _saving = false;
      _saved = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.showTellTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Text(
              l10n.showTellIntro,
              style: TextStyle(
                height: 1.5,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: _take,
              icon: const Icon(Icons.photo_camera_rounded),
              label: Text(l10n.showTellTake),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_path != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: widget.preview?.call(File(_path!)) ??
                    Image.file(
                      File(_path!),
                      height: 200,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        height: 200,
                        color: theme.colorScheme.surfaceContainerHigh,
                        child: Center(child: Text(l10n.showTellMissing)),
                      ),
                    ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(l10n.showTellPick, style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final caption in kShowTellCaptions)
                    ChoiceChip(
                      label: Text(_label(l10n, caption)),
                      selected: _caption == caption,
                      onSelected:
                          _saving || _saved ? null : (_) => _save(caption),
                    ),
                ],
              ),
              if (_caption != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  _petLine(l10n, _caption!),
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ],
            const SizedBox(height: AppSpacing.xxl),
            Text(
              l10n.showTellPast,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_store.entries.isEmpty)
              Text(
                l10n.showTellEmpty,
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              )
            else
              for (final entry in _store.entries.reversed.take(10))
                ListTile(
                  leading: const Icon(Icons.image_outlined),
                  title: Text(_label(l10n, entry.caption)),
                  subtitle: Text(
                    '${entry.at.day.toString().padLeft(2, '0')}/${entry.at.month.toString().padLeft(2, '0')}/${entry.at.year}',
                  ),
                ),
          ],
        ),
      ),
    );
  }

  /// The pet repeats the child's own word. No interpretation of the pixels.
  String _petLine(AppLocalizations l10n, String caption) => switch (caption) {
        'funny' => l10n.showTellPetFunny,
        'happy' => l10n.showTellPetHappy,
        'sad' => l10n.showTellPetSad,
        'soft' => l10n.showTellPetSoft,
        'loud' => l10n.showTellPetLoud,
        _ => l10n.showTellPetQuiet,
      };

  String _label(AppLocalizations l10n, String caption) => switch (caption) {
        'funny' => l10n.showTellFunny,
        'happy' => l10n.showTellHappy,
        'sad' => l10n.showTellSad,
        'soft' => l10n.showTellSoft,
        'loud' => l10n.showTellLoud,
        _ => l10n.showTellQuiet,
      };
}

/// Six words a child can use without having to invent one under pressure.
const kShowTellCaptions = <String>[
  'funny',
  'happy',
  'sad',
  'soft',
  'loud',
  'quiet',
];
