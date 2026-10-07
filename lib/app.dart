import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_colors.dart';
import 'core/utils/app_locale.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'l10n/app_localizations.dart';
import 'providers/app_language.dart';
import 'providers/pet_provider.dart';
import 'services/floating_service.dart';
import 'services/notification_service.dart';

class RafiqApp extends ConsumerStatefulWidget {
  const RafiqApp({super.key});

  @override
  ConsumerState<RafiqApp> createState() => _RafiqAppState();
}

class _RafiqAppState extends ConsumerState<RafiqApp> {
  AppLifecycleListener? _life;

  @override
  void initState() {
    super.initState();
    NotificationService.init().catchError((Object error) {
      debugPrint('Notification init failed: $error');
    });
    // The floating pet lives outside the app only.
    FloatingService.onAppForeground();
    _life = AppLifecycleListener(
      onResume: FloatingService.onAppForeground,
      onHide: () => FloatingService.onAppBackground(
        ref.read(petProvider.notifier).overlaySnapshot(),
      ),
    );
  }

  @override
  void dispose() {
    _life?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Only whether a pet exists matters here; watching the whole state
    // rebuilt the MaterialApp on every one-second vitals tick.
    final hasPet = ref.watch(petProvider.select((p) => p != null));
    final loadStatus = ref.watch(petLoadStatusProvider);
    final languageMode = ref.watch(appLanguageModeProvider);
    return MaterialApp(
      title: 'AnimAi',
      debugShowCheckedModeBanner: false,
      // A null locale means "follow the device"; Arabic brings RTL along with
      // it through the localization delegates below.
      locale: resolveAppLocale(languageMode),
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.background,
        primaryColor: AppColors.primary,
        colorScheme: const ColorScheme.dark(
          primary: AppColors.primary,
          surface: AppColors.surface,
        ),
      ),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en'),
        Locale('ar'),
      ],
      home: hasPet
          ? const HomeScreen()
          : loadStatus == PetLoadStatus.loading
              ? const _StartupSplash()
              : const OnboardingScreen(),
    );
  }
}

class _StartupSplash extends StatelessWidget {
  const _StartupSplash();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
