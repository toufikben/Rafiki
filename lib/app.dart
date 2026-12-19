import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/app_locale.dart';
import 'features/alarm/alarm_screen.dart';
import 'features/alarm/story_screen.dart';
import 'core/kids_mode.dart';
import 'features/shell/app_shell.dart';
import 'features/kids/kids_rest_screen.dart';
import 'features/social/play_date_screens.dart';
import 'services/system_service.dart';
import 'social/friend_card.dart';
import 'features/onboarding/intro_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'l10n/app_localizations.dart';
import 'providers/app_language.dart';
import 'providers/pet_provider.dart';
import 'services/ad_service.dart';
import 'services/floating_service.dart';
import 'services/home_widget_service.dart';
import 'services/purchase_service.dart';
import 'services/notification_service.dart';

/// Lets notification taps open a screen from outside the widget tree.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

/// Bumped each time the home-screen widget's feed button is tapped. The home
/// screen listens and feeds the pet; the widget's own click stream only fires
/// when the activity is reused, not when the tap started the app.
final widgetFeedRequestProvider = StateProvider<int>((_) => 0);

class RafiqApp extends ConsumerStatefulWidget {
  const RafiqApp({super.key});

  @override
  ConsumerState<RafiqApp> createState() => _RafiqAppState();
}

class _RafiqAppState extends ConsumerState<RafiqApp> {
  AppLifecycleListener? _life;
  Timer? _kidsTimer;
  bool _foreground = true;

  /// First run shows four short explanation pages before asking for a name.
  /// Local to this widget: a pet cannot exist before onboarding finishes, so
  /// there is nothing to persist — a fresh install always starts at page one.
  bool _introDone = false;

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
    // A link that opened the app: a friend's visit from a QR code, or the
    // widget's feed button.
    SystemService.listenForLinks(_onLink);
    SystemService.takeLink().then((link) {
      if (link == null) return;
      Future<void>.delayed(
          const Duration(milliseconds: 1200), () => _onLink(link));
    });
    // The floating pet lives outside the app only.
    FloatingService.onAppForeground();
    _life = AppLifecycleListener(
      onResume: () {
        _foreground = true;
        FloatingService.onAppForeground();
      },
      onHide: () {
        _foreground = false;
        FloatingService.onAppBackground(
          ref.read(petProvider.notifier).overlaySnapshot(),
        );
      },
    );
    // Kids mode counts play time, a minute at a time, while on screen.
    _kidsTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (_foreground) ref.read(kidsModeProvider).tickMinute();
    });
    // Kids mode is read from the database after the ad SDK may already have
    // been initialized. Mirror it as soon as it is known and on every parent
    // toggle so no ad is requested or shown while the child profile is on.
    final kids = ref.read(kidsModeProvider);
    kids.addListener(_syncAdGate);
    _syncAdGate();
  }

  void _syncAdGate() {
    final kids = ref.read(kidsModeProvider);
    AdService.setKidsMode(kids.enabled);
    // The same switch has to reach the model, not only the ads. Kids mode is
    // documented as "conversation never reaches the language model", and the
    // chat screen enforces that per call — but a document summary, a bedtime
    // story, a diary page and a prepared joke do not go through the chat
    // screen. Mirroring it here covers every path at once, exactly as the ad
    // gate does for ads.
    ref.read(petProvider.notifier).ai.localChat.useModel = !kids.enabled;
    if (!kids.loaded || PurchaseService.hasAccess) return;
    // If kids mode was off at cold start, init was a no-op; this call is
    // idempotent and lets ads load only now that the profile is known.
    AdService.init().catchError((Object error) {
      debugPrint('Deferred ads init failed: $error');
    });
  }

  void _onLink(String link) {
    if (link.startsWith('rafiq://')) {
      if (Uri.tryParse(link)?.host == HomeWidgetService.feedHost) {
        ref.read(widgetFeedRequestProvider.notifier).state++;
      }
      return;
    }
    _openVisit(link);
  }

  void _openVisit(String link) {
    final card = FriendCard.parse(link);
    final nav = rootNavigatorKey.currentState;
    if (card == null || nav == null || ref.read(petProvider) == null) return;
    nav.push(
        MaterialPageRoute<void>(builder: (_) => PlayDateScene(friend: card)));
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
    ref.read(kidsModeProvider).removeListener(_syncAdGate);
    _life?.dispose();
    _kidsTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Only whether a pet exists matters here; watching the whole state
    // rebuilt the MaterialApp on every one-second vitals tick.
    final hasPet = ref.watch(petProvider.select((p) => p != null));
    final loadStatus = ref.watch(petLoadStatusProvider);
    final languageMode = ref.watch(appLanguageModeProvider);
    final resting = ref.watch(kidsModeProvider.select((k) => k.resting));
    return MaterialApp(
      title: 'AnimAi',
      navigatorKey: rootNavigatorKey,
      debugShowCheckedModeBanner: false,
      // A null locale means "follow the device"; Arabic brings RTL along with
      // it through the localization delegates below.
      locale: resolveAppLocale(languageMode),
      theme: AppTheme.dark(),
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
          ? (resting ? const KidsRestScreen() : const AppShell())
          : loadStatus == PetLoadStatus.loading
              ? const _StartupSplash()
              : _introDone
                  ? const OnboardingScreen()
                  : IntroScreen(
                      onFinished: () => setState(() => _introDone = true),
                    ),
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
