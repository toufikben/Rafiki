import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:rafiq/core/theme/app_theme.dart';
import 'package:rafiq/features/play/show_tell_screen.dart';
import 'package:rafiq/features/play/show_tell_store.dart';
import 'package:rafiq/l10n/app_localizations.dart';

/// A picker that returns a path without opening a camera. `pickImage` is not
/// final, so a test can override it and keep the production signature.
class _FakePicker extends ImagePicker {
  _FakePicker(this.path);

  final String path;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    lastSource = source;
    return XFile(path);
  }

  ImageSource? lastSource;
}

Widget _app(ShowTellStore store, ImagePicker picker) => MaterialApp(
      theme: AppTheme.dark(),
      locale: const Locale('en'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
      // A plain box instead of Image.file: decoding a real image never finishes
      // under fake_async, so the test replaces only the picture, not the page.
      home: ShowTellScreen(
        store: store,
        picker: picker,
        preview: (file) =>
            const SizedBox(height: 200, key: ValueKey('preview')),
      ),
    );

void main() {
  testWidgets('a photo is shown with six words and saves the chosen one',
      (tester) async {
    final picker = _FakePicker('photos/photo.jpg');
    final store = ShowTellStore.inMemory(const []);

    await tester.pumpWidget(_app(store, picker));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Take a picture'));
    await tester.pumpAndSettle();

    expect(picker.lastSource, ImageSource.camera);
    expect(find.byKey(const ValueKey('preview')), findsOneWidget);
    expect(find.text('What did you show?'), findsOneWidget);
    expect(find.text('Funny'), findsOneWidget);
    expect(find.text('Quiet'), findsOneWidget);

    await tester.tap(find.text('Funny'));
    await tester.pumpAndSettle();

    // The pet repeats the person's word; it does not claim to read the pixels.
    expect(
      find.text('You showed me something funny. Thank you for telling me.'),
      findsOneWidget,
    );
    expect(store.entries, hasLength(1));
    expect(store.entries.first.caption, 'funny');
  });

  testWidgets('the caption list covers all six words', (tester) async {
    final store = ShowTellStore.inMemory(const []);
    final picker = _FakePicker('x.jpg');
    await tester.pumpWidget(_app(store, picker));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Take a picture'));
    await tester.pumpAndSettle();

    for (final word in ['Funny', 'Happy', 'Sad', 'Soft', 'Loud', 'Quiet']) {
      expect(find.text(word), findsOneWidget);
    }
  });

  testWidgets('no claim that the pet sees or understands the image',
      (tester) async {
    final store = ShowTellStore.inMemory(const []);
    await tester.pumpWidget(_app(store, _FakePicker('x.jpg')));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('It does not look at the picture'),
      findsOneWidget,
    );
  });
}
