import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'ads/ad_providers.dart';
import 'core/config/app_config.dart';
import 'notifications/reminder_sync.dart';
import 'router.dart';
import 'state/refreshers.dart';
import 'state/settings.dart';
import 'ui/theme/app_theme.dart';

class NexusApp extends ConsumerStatefulWidget {
  const NexusApp({super.key});

  @override
  ConsumerState<NexusApp> createState() => _NexusAppState();
}

class _NexusAppState extends ConsumerState<NexusApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    final ads = ref.read(adManagerProvider);
    _lifecycle = AppLifecycleListener(
      onHide: ads.onAppBackgrounded,
      onShow: ads.onAppForegrounded,
    );
    // Consent + SDK initialisation only after the first frame, so the first
    // screen is never blocked by ads.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final done = ref.read(settingsProvider).onboardingDone;
      ads.appReady = done;
      if (done) unawaited(ads.initialise());
      final s = ref.read(settingsProvider);
      // Fetch fresh core data on launch (skipped by data saver; cached data
      // is shown meanwhile and kept if the network is unavailable).
      if (done && s.refreshOnLaunch && !s.dataSaver) unawaited(Refresh.core(ref));
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final router = ref.watch(routerProvider);
    ref.watch(reminderSyncProvider);
    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      themeMode: settings.themeMode,
      theme: AppTheme.build(Brightness.light, settings.accent),
      darkTheme: AppTheme.build(Brightness.dark, settings.accent),
      themeAnimationDuration: const Duration(milliseconds: 250),
      routerConfig: router,
    );
  }
}
