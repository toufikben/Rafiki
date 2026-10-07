import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_colors.dart';
import 'core/utils/app_locale.dart';
import 'features/alarm/alarm_screen.dart';
import 'features/alarm/story_screen.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'l10n/app_localizations.dart';
import 'providers/app_language.dart';
import 'providers/pet_provider.dart';
import 'services/floating_service.dart';
import 'services/notification_service.dart';

/// Lets notification taps open a screen from outside the widget tree.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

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
    // An alarm or a bedtime reminder opens its own screen.
    NotificationService.onTap = _openFromNotification;
    NotificationService.launchPayload().then((payload) {
      if (payload == null) return;
      // Wait for the pet to be loaded and the first screen to be up.
      Future<void>.delayed(const Duration(milliseconds: 1200), () {
        _openFromNotification(payload);
      });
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

  void _openFromNotification(String? payload) {
    final nav = rootNavigatorKey.currentState;
    if (nav == null || ref.read(petProvider) == null) return;
    final Widget? screen = switch (payload) {
      NotificationService.alarmPayload => const AlarmScreen(),
      NotificationService.storyPayload => const StoryScreen(),
      _ => null,
    };
    if (screen != null) {
      nav.push(MaterialPageRoute<void>(builder: (_) => screen));
    }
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
      navigatorKey: rootNavigatorKey,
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
