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

  test('the stock Flutter launcher bitmaps are gone', () {
    // minSdk is 26, so mipmap-anydpi-v26 always resolves. Leaving the template
    // PNGs behind means the store listing and any density-specific loader still
    // shows the Flutter bolt.
    for (final density in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
      expect(
        File('android/app/src/main/res/mipmap-$density/ic_launcher.png')
            .existsSync(),
        isFalse,
        reason: 'mipmap-$density still carries the template icon',
      );
    }
  });

  test('the cold start paints the brand, not a bare system background', () {
    const res = 'android/app/src/main/res';

    // One launch background for every API level, in the app's own indigo with
    // the companion's face centred in it.
    expect(File('$res/drawable-v21/launch_background.xml').existsSync(), isFalse,
        reason: 'the template still overrides the branded background');
    final splash =
        File('$res/drawable/launch_background.xml').readAsStringSync();
    expect(splash, contains('@color/brandIndigo'));
    expect(splash, contains('@drawable/ic_launcher_foreground'));
    expect(File('$res/values/colors.xml').readAsStringSync(),
        contains('#1A1A2E'),
        reason: 'the splash indigo is the one the app paints with');

    // The themed window background is what the launcher shows before Flutter's
    // first frame, in both light and dark.
    for (final path in ['$res/values/styles.xml', '$res/values-night/styles.xml']) {
      expect(File(path).readAsStringSync(),
          contains('@drawable/launch_background'),
          reason: '$path does not use the branded launch background');
    }
  });

  test('Android 12 shows the same mark as the system splash', () {
    // On API 31+ the platform draws its own splash over windowBackground, so
    // without these theme entries the brand appears one frame and then jumps.
    final v31 =
        File('android/app/src/main/res/values-v31/styles.xml').readAsStringSync();

    expect(v31, contains('windowSplashScreenBackground'));
    expect(v31, contains('@color/brandIndigo'));
    expect(v31, contains('windowSplashScreenAnimatedIcon'));
    expect(v31, contains('@drawable/ic_launcher_foreground'));
  });
}
