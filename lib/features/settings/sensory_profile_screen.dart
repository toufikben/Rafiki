import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/database.dart';
import '../../l10n/app_localizations.dart';
import '../../services/haptics.dart';
import 'sensory_profile.dart';

/// `AT-16`: save the sensory settings to a file, and put them back from one.
///
/// ## Why a file and not a server
///
/// A profile on a server is an account, an account is a login, and a login is
/// the permissions wall this app exists not to have. A file the parent keeps is
/// the same guarantee with no infrastructure and nothing to breach.
///
/// ## Why the export writes to a shareable location
///
/// `getApplicationDocumentsDirectory` rather than a cache directory: a cache
/// file can be cleared by the system without telling anyone, and a profile the
/// parent saved is not a cache entry. The path is shown so the parent can find
/// it, and the file name carries the date so two exports do not overwrite each
/// other.
class SensoryProfileScreen extends StatefulWidget {
  const SensoryProfileScreen({super.key});

  @override
  State<SensoryProfileScreen> createState() => _SensoryProfileScreenState();
}

class _SensoryProfileScreenState extends State<SensoryProfileScreen> {
  bool _busy = false;

  /// The last thing that happened, shown rather than announced in a snackbar.
  ///
  /// A snackbar disappears while the parent is still reading it, and this is a
  /// screen where the parent needs to know whether their settings are safe.
  String _status = '';
  bool _statusIsError = false;

  Future<void> _export() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _status = '';
    });
    try {
      final settings = await Database.getSettings();
      final profile = SensoryProfile.fromSettings(settings);
      final dir = await getApplicationDocumentsDirectory();
      final stamp = DateTime.now()
          .toIso8601String()
          .substring(0, 10);
      final file = File('${dir.path}/rafiq-sensory-$stamp.json');
      await file.writeAsString(profile.encode(), flush: true);
      if (!mounted) return;
      Sense.selectionClick();
      setState(() {
        _statusIsError = false;
        _status = '${l10n.profileSaved}\n${file.path}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusIsError = true;
        _status = '${l10n.profileExportFailed}\n$e';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _status = '';
    });
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      final path = picked?.path;
      if (path == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      // Read from the path rather than from bytes: `file_picker` 13 does not
      // offer `withData` on `pickFile`, and a profile file is small enough that
      // one read is the whole cost.
      final text = await File(path).readAsString();

      final result = decodeProfile(text);
      if (!result.isOk) {
        if (!mounted) return;
        setState(() {
          _statusIsError = true;
          // The named failure, not "could not read the file". A parent who is
          // told *what* is wrong can fix it; one told that something failed
          // cannot do anything but try again.
          _status = result.detail;
        });
        return;
      }

      final settings = await Database.getSettings();
      result.profile!.applyTo(settings);
      await Database.saveSettings(settings);

      if (!mounted) return;
      Sense.selectionClick();
      setState(() {
        _statusIsError = false;
        _status = l10n.profileRestored;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusIsError = true;
        _status = '${l10n.profileImportFailed}\n$e';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.profileTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(l10n.profileExplain, style: const TextStyle(height: 1.5)),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _busy ? null : _export,
              icon: const Icon(Icons.save_alt),
              label: Text(l10n.profileSave),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : _import,
              icon: const Icon(Icons.restore),
              label: Text(l10n.profileRestore),
            ),
            if (_busy) ...[
              const SizedBox(height: 20),
              const Center(child: CircularProgressIndicator()),
            ],
            if (_status.isNotEmpty) ...[
              const SizedBox(height: 20),
              Card(
                color: _statusIsError
                    ? Theme.of(context).colorScheme.errorContainer
                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: SelectableText(
                    _status,
                    style: TextStyle(
                      height: 1.45,
                      color: _statusIsError
                          ? Theme.of(context).colorScheme.onErrorContainer
                          : null,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            Text(
              l10n.profileWhatIsIncluded,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.profileContents,
              style: const TextStyle(height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}
