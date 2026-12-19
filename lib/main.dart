import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:audio_service/audio_service.dart';
import 'core/theme/app_theme.dart';
import 'core/services/local_cache_service.dart';
import 'core/services/audio_handler.dart';
import 'core/services/device_status_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/music_download_service.dart';
import 'data/services/supabase_service.dart';
import 'providers/theme_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/stage_provider.dart';
import 'providers/audio_provider.dart';
import 'providers/world_provider.dart';
import 'providers/memories_provider.dart';
import 'providers/vault_provider.dart';
import 'features/auth/screens/auth_screen.dart';
import 'features/stage/screens/stage_screen.dart';
import 'features/world/screens/world_screen.dart';
import 'features/memories/screens/memories_screen.dart';
import 'features/vault/screens/vault_screen.dart';
import 'features/together/screens/together_screen.dart';
import 'features/splash/screens/splash_screen.dart';
import 'features/music/screens/listen_together_screen.dart';
import 'features/stage/screens/daily_care_screen.dart';
import 'features/dossier/screens/obsession_dossier_screen.dart';
import 'features/watch_together/screens/watch_lobby_screen.dart';
import 'widgets/custom_bottom_nav.dart';
import 'widgets/directional_tab_view.dart';
import 'core/services/update_service.dart';
import 'core/widgets/liquid_glass/shared_living_theme_background.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
    final notification = message.notification;
    final data = message.data;

    // Silent background wake trigger for Mode B on-demand telemetry
    if (data['action'] == 'COLLECT_TELEMETRY' || data['type'] == 'REQUEST_TELEMETRY') {
      await DeviceStatusService.collectLiveTelemetryNow();
      return;
    }

    final title = notification?.title ?? data['title'] ?? 'Pages of Us ✦';
    final body = notification?.body ?? data['body'] ?? 'Your partner shared something special in your sanctuary.';
    final payload = data['payload'] ?? 'tab_0';

    final localNotifications = FlutterLocalNotificationsPlugin();
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    await localNotifications.initialize(const InitializationSettings(android: androidSettings));

    const androidDetails = AndroidNotificationDetails(
      'com.pagesofus.app.partner',
      'Partner Moments & Letters',
      importance: Importance.max,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
      color: Color(0xFFE07A5F),
      enableVibration: true,
      styleInformation: BigTextStyleInformation(''),
      actions: <AndroidNotificationAction>[
        AndroidNotificationAction(
          'action_send_love',
          '❤️ Send Love',
          showsUserInterface: false,
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          'action_open_sanctuary',
          '✨ Open Sanctuary',
          showsUserInterface: true,
        ),
      ],
    );

    await localNotifications.show(
      DateTime.now().millisecondsSinceEpoch % 100000,
      title,
      body,
      const NotificationDetails(android: androidDetails),
      payload: payload,
    );
  } catch (_) {}
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Match touch/scroll sampling to 90Hz/120Hz Android displays for silky-smooth scrolling.
  GestureBinding.instance.resamplingEnabled = true;
  // Cap decoded image memory so long sessions stay smooth & crash-free on mid-range Android devices.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 75 << 20;
  PaintingBinding.instance.imageCache.maximumSize = 220;

  // Silence all logs in release mode for maximum performance & zero log exposure
  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }

  // 1. Instant local storage cache + Firebase Core in parallel
  await Future.wait([
    LocalCacheService.init(),
    () async {
      try {
        await Firebase.initializeApp();
        FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
      } catch (_) {}
    }(),
  ]);

  // 2. Initialize Supabase, AudioService & NotificationService in parallel
  SanctuaryAudioHandler? audioHandler;
  await Future.wait([
    SupabaseService.init().catchError((_) {}),
    () async {
      try {
        audioHandler = await AudioService.init(
          builder: () => SanctuaryAudioHandler(),
          config: const AudioServiceConfig(
            androidNotificationChannelId: 'com.pagesofus.app.music',
            androidNotificationChannelName: 'Sanctuary Music',
            androidNotificationOngoing: true,
            androidStopForegroundOnPause: true,
          ),
        );
      } catch (e) {
        debugPrint('AudioService init error: $e');
      }
    }(),
    () async {
      try {
        await NotificationService.init();
      } catch (e) {
        debugPrint('NotificationService init error: $e');
      }
    }(),
  ]);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => StageProvider()),
        ChangeNotifierProvider(create: (_) => AudioProvider(audioHandler: audioHandler)),
        ChangeNotifierProvider(create: (_) => WorldProvider()),
        ChangeNotifierProvider(create: (_) => MemoriesProvider()),
        ChangeNotifierProvider(create: (_) => VaultProvider()),
        ChangeNotifierProvider.value(value: MusicDownloadService.instance),
      ],
      child: const PagesOfUsApp(),
    ),
  );
}

class PagesOfUsApp extends StatelessWidget {
  const PagesOfUsApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();

    return MaterialApp(
      title: 'Pages of Us',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.fromPalette(
        themeProvider.isEyeComfort
            ? themeProvider.currentTheme.lightPalette.withEyeComfort(false)
            : themeProvider.currentTheme.lightPalette,
        isDark: false,
      ),
      darkTheme: AppTheme.fromPalette(
        themeProvider.isEyeComfort
            ? themeProvider.currentTheme.darkPalette.withEyeComfort(true)
            : themeProvider.currentTheme.darkPalette,
        isDark: true,
      ),
      themeMode: themeProvider.isDark ? ThemeMode.dark : ThemeMode.light,
      home: const SplashScreen(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    // Instant check from local cache / provider state
    if (!authProvider.isAuthenticated) {
      return const AuthScreen();
    }

    return const MainNavigationScaffold();
  }
}

class MainNavigationScaffold extends StatefulWidget {
  const MainNavigationScaffold({super.key});

  @override
  State<MainNavigationScaffold> createState() => _MainNavigationScaffoldState();
}

class _MainNavigationScaffoldState extends State<MainNavigationScaffold> with WidgetsBindingObserver {
  int _currentIndex = 0;
  final Set<int> _loadedTabs = {0};
  String? _syncedSpaceId;
  String? _syncedPartnerId;
  String? _syncedPartnerName;
  StreamSubscription? _notifSub;
  StreamSubscription? _themeSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    DeviceStatusService.recordAppLifecycleForeground(true);

    // Toast when partner changes shared theme in real-time
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _themeSub = context.read<ThemeProvider>().partnerThemeUpdates.listen((msg) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(msg),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      });
    });

    // Deep-linking from notification taps (both warm and cold start)
    _notifSub = NotificationService.selectNotificationStream.stream.listen((payload) {
      if (!mounted || payload == null) return;
      _handleNotificationPayload(payload);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final launchPayload = await NotificationService.getInitialLaunchPayload();
      if (mounted && launchPayload != null && launchPayload.isNotEmpty) {
        _handleNotificationPayload(launchPayload);
      }
      Future.delayed(const Duration(milliseconds: 2000), () {
        if (mounted) {
          UpdateService.checkAndPrompt(context);
        }
      });
    });
  }

  void _handleNotificationPayload(String payload) {
    if (!mounted) return;
    if (payload == 'tab_0' ||
        payload == 'daily_sync' ||
        payload == 'pinned_note' ||
        payload == 'pairing_success' ||
        payload == 'couple_goals' ||
        payload == 'touch') {
      setState(() {
        _currentIndex = 0;
        _loadedTabs.add(0);
      });
    } else if (payload == 'daily_care' || payload.startsWith('daily_care:')) {
      setState(() {
        _currentIndex = 0;
        _loadedTabs.add(0);
      });
      DailyCareScreen.show(context);
    } else if (payload == 'dossier') {
      setState(() {
        _currentIndex = 1;
        _loadedTabs.add(1);
      });
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const ObsessionDossierScreen()),
      );
    } else if (payload == 'tab_1' || payload == 'partner_weather') {
      setState(() {
        _currentIndex = 1;
        _loadedTabs.add(1);
      });
    } else if (payload == 'tab_2' || payload.startsWith('memory_') || payload.startsWith('letter_')) {
      final memoriesProv = context.read<MemoriesProvider>();
      memoriesProv.requestSubTab(payload.startsWith('letter_') ? 1 : 0);
      setState(() {
        _currentIndex = 2;
        _loadedTabs.add(2);
      });
    } else if (payload == 'tab_3' || payload.startsWith('vault_')) {
      setState(() {
        _currentIndex = 3;
        _loadedTabs.add(3);
      });
    } else if (payload == 'listen_together') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const ListenTogetherScreen()),
      );
    } else if (payload.startsWith('watch_together')) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const WatchLobbyScreen()),
      );
    }
  }

  @override
  void dispose() {
    _notifSub?.cancel();
    _themeSub?.cancel();
    DeviceStatusService.recordAppLifecycleForeground(false);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  DateTime? _pausedAt;
  DateTime? _lastLifecycleSyncAt;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      DeviceStatusService.recordAppLifecycleForeground(true);
      // Deterministic reopen: if returning after >= 3 minutes away (so quick Settings/Picker
      // flows remain undisturbed), guide the user cleanly back to Home (Today).
      final pausedDuration = _pausedAt != null ? DateTime.now().difference(_pausedAt!) : Duration.zero;
      _pausedAt = null;
      if (pausedDuration.inMinutes >= 3 && _currentIndex != 0) {
        setState(() {
          _currentIndex = 0;
          _loadedTabs.add(0);
        });
      }
      final now = DateTime.now();
      if (_lastLifecycleSyncAt == null ||
          now.difference(_lastLifecycleSyncAt!).inSeconds >= 30) {
        _lastLifecycleSyncAt = now;
        final auth = context.read<AuthProvider>();
        if (auth.user != null) {
          auth.refreshUserData(auth.user!.id);
        }
        context.read<WorldProvider>().syncHardwareStepsAndLocationNow();
        context.read<MemoriesProvider>().refreshAll();
        context.read<VaultProvider>().refreshVaults();
        context.read<StageProvider>().refreshSharedStageData();
        UpdateService.checkAndPrompt(context);
      }
    } else if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
      DeviceStatusService.recordAppLifecycleForeground(false);
    } else if (state == AppLifecycleState.detached) {
      _pausedAt = DateTime.now();
      DeviceStatusService.recordAppLifecycleForeground(false);
      // App was cleared from recents / detached: reset back to Home ('Today').
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        if (_currentIndex != 0) {
          setState(() => _currentIndex = 0);
        }
      }
      if (mounted) {
        context.read<WorldProvider>().flushPersistenceNow();
        final audioProvider = context.read<AudioProvider>();
        // Atmosphere sounds strictly stop when leaving the app!
        audioProvider.stopAtmosphereOnExit();
        // Songs continue only if user enabled background playback
        if (!audioProvider.allowBackgroundPlayback && audioProvider.isSongPlaying) {
          audioProvider.pauseSong();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDark;
    final authProvider = context.watch<AuthProvider>();

    // Reactively connect space listeners whenever user pairs or space changes
    final space = authProvider.space;
    final user = authProvider.user;
    final partner = authProvider.partner;
    final effectiveSpaceId = space?.id ?? user?.spaceId;

    String? effectivePartnerId;
    if (user != null) {
      if (partner?.id != null && partner!.id.isNotEmpty) {
        effectivePartnerId = partner.id;
      } else if (space?.partnerId != null && space!.partnerId!.isNotEmpty && space.partnerId != user.id) {
        effectivePartnerId = space.partnerId;
      } else if (space != null) {
        final memberOther = space.members.firstWhere((m) => m != user.id, orElse: () => '');
        if (memberOther.isNotEmpty) {
          effectivePartnerId = memberOther;
        }
      }
      if ((effectivePartnerId == null || effectivePartnerId.isEmpty) &&
          user.partnerId != null &&
          user.partnerId!.isNotEmpty &&
          user.partnerId != user.id) {
        effectivePartnerId = user.partnerId;
      }
    }
    final effectivePartnerName = partner?.nickname ??
        LocalCacheService.getCachedPartner()?['nickname']?.toString();

    if (user == null) {
      _syncedSpaceId = null;
      _syncedPartnerId = null;
      _syncedPartnerName = null;
    } else if (effectiveSpaceId != null && effectiveSpaceId.isNotEmpty) {
      if (_syncedSpaceId != effectiveSpaceId ||
          _syncedPartnerId != effectivePartnerId ||
          _syncedPartnerName != effectivePartnerName) {
        _syncedSpaceId = effectiveSpaceId;
        _syncedPartnerId = effectivePartnerId;
        _syncedPartnerName = effectivePartnerName;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          // Prioritize visible Today + Theme state on frame 1; stagger
          // secondary providers so boot doesn't spike CPU/SQLite/network at once.
          context.read<StageProvider>().initSpaceListeners(
                effectiveSpaceId,
                user.id,
                effectivePartnerId,
              );
          context.read<ThemeProvider>().initThemeSync(
                effectiveSpaceId,
                user.id,
                user.nickname,
              );

          Future.delayed(const Duration(milliseconds: 120), () {
            if (!mounted) return;
            final worldProvider = context.read<WorldProvider>();
            worldProvider.initWorldSync(
              spaceId: effectiveSpaceId,
              currentUserId: user.id,
              partnerId: effectivePartnerId,
            );
            worldProvider.ensureTrackingStartedIfPermitted(
              spaceId: effectiveSpaceId,
              currentUserId: user.id,
              nickname: user.nickname,
              avatarUrl: user.avatarUrl,
            );
          });

          Future.delayed(const Duration(milliseconds: 260), () {
            if (!mounted) return;
            context.read<AudioProvider>().initMusicSync(
                  effectiveSpaceId,
                  userId: user.id,
                );
          });

          Future.delayed(const Duration(milliseconds: 400), () {
            if (!mounted) return;
            context.read<VaultProvider>().initVaultSync(
                  spaceId: effectiveSpaceId,
                  currentUserId: user.id,
                  currentUserNickname: user.nickname,
                  partnerId: effectivePartnerId,
                  partnerNickname: effectivePartnerName,
                );
          });

          Future.delayed(const Duration(milliseconds: 540), () {
            if (!mounted) return;
            context.read<MemoriesProvider>().initMemoriesSync(
                  spaceId: effectiveSpaceId,
                  currentUserId: user.id,
                  currentUserNickname: user.nickname,
                  partnerId: effectivePartnerId,
                  partnerNickname: effectivePartnerName,
                );
          });
        });
      }
    }

    final systemOverlay = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    );

    final screens = [
      RepaintBoundary(
        child: StageScreen(
          onGoToMemories: () => setState(() {
            _currentIndex = 2;
            _loadedTabs.add(2);
          }),
          onSelectTab: (index) => setState(() {
            _currentIndex = index;
            _loadedTabs.add(index);
          }),
        ),
      ),
      RepaintBoundary(
        child: _loadedTabs.contains(1) ? const WorldScreen() : const SizedBox.shrink(),
      ),
      RepaintBoundary(
        child: _loadedTabs.contains(2) ? const MemoriesScreen() : const SizedBox.shrink(),
      ),
      RepaintBoundary(
        child: _loadedTabs.contains(3) ? const VaultScreen() : const SizedBox.shrink(),
      ),
      RepaintBoundary(
        child: _loadedTabs.contains(4) ? const TogetherScreen() : const SizedBox.shrink(),
      ),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_currentIndex != 0) {
          setState(() {
            _currentIndex = 0;
            _loadedTabs.add(0);
          });
        } else {
          SystemNavigator.pop();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemOverlay,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: false,
          body: SharedLivingThemeBackground(
            child: DirectionalTabView(
              currentIndex: _currentIndex,
              children: screens,
            ),
          ),
          bottomNavigationBar: CustomBottomNav(
            currentIndex: _currentIndex,
            onTabSelected: (index) => setState(() {
              _currentIndex = index;
              _loadedTabs.add(index);
            }),
          ),
        ),
      ),
    );
  }
}
