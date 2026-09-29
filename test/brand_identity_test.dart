import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The brand is one name, said the same way everywhere the phone or the user
/// can see it. The launcher label, the Dart title and the ARB strings cannot
/// see each other at compile time, so nothing but reading the files keeps them
/// from drifting back apart.
void main() {
  const brand = 'AnimAi';

  test('the launcher label carries the brand', () {
    expect(File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
        contains('android:label="$brand"'));
  });

  test('the app route title carries the brand', () {
    expect(File('lib/app.dart').readAsStringSync(), contains("title: '$brand'"));
  });

  test('both locales ship the same brand string', () {
    for (final path in ['lib/l10n/app_en.arb', 'lib/l10n/app_ar.arb']) {
      expect(File(path).readAsStringSync(), contains('"appTitle": "$brand"'),
          reason: '$path still says something else');
    }
  });

  test('the floating notification carries the brand', () {
    expect(File('lib/services/floating_service.dart').readAsStringSync(),
        contains("overlayTitle: '$brand'"));
  });

  test('no text the user reads still says the old name', () {
    for (final path in [
      'lib/features/settings/legal_information_screen.dart',
      'lib/features/diagnostics/diagnostics_screen.dart',
    ]) {
      expect(File(path).readAsStringSync(), isNot(contains('Rafiq')),
          reason: '$path still names the old app');
    }
  });

  test('the launcher ships an adaptive icon, not the framework default', () {
    const icon = 'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml';
    final xml = File(icon).readAsStringSync();

    expect(xml, contains('@drawable/ic_launcher_background'));
    expect(xml, contains('@drawable/ic_launcher_foreground'));
    // The mark is the companion's own fur colour, so the icon cannot silently
    // fall back to a placeholder that happens to compile.
    expect(
      File('android/app/src/main/res/drawable/ic_launcher_foreground.xml')
          .readAsStringSync(),
      contains('#C98A46'),
    );
  });
}
