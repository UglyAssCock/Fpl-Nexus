import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/app_config.dart';
import '../core/storage/settings_store.dart';
import '../ui/theme/app_theme.dart';
import 'core_providers.dart';

@immutable
class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.accent = AccentColor.blue,
    this.onboardingDone = false,
    this.exitConfirmation = true,
    this.notifyDeadline = false,
    this.deadlineLeads = defaultDeadlineLeads,
    this.notifyKickoff = false,
    this.notifyFavouriteOnly = true,
    this.notifyResults = false,
    this.autoRefreshLive = true,
    this.liveRefreshSeconds = 60,
    this.refreshOnLaunch = true,
    this.dataSaver = false,
    this.officialImages = AppConfig.officialImagesDefault,
  });

  final ThemeMode themeMode;
  final AccentColor accent;
  final bool onboardingDone;
  final bool exitConfirmation;
  final bool notifyDeadline;
  /// Minutes before each deadline. 1440 (24 h) and 120 (2 h) are the
  /// presets; any other value is a user-chosen custom reminder.
  final List<int> deadlineLeads;
  static const defaultDeadlineLeads = [1440, 120];
  List<int> get customDeadlineLeads =>
      deadlineLeads.where((m) => m != 1440 && m != 120).toList()..sort();
  final bool notifyKickoff;
  final bool notifyFavouriteOnly;
  final bool notifyResults;
  final bool autoRefreshLive;
  final int liveRefreshSeconds;
  final bool refreshOnLaunch;
  final bool dataSaver;

  /// Load club badges, kits and player photos from the official FPL image
  /// servers. When off (or offline) drawn placeholders are shown instead.
  final bool officialImages;

  AppSettings copyWith({
    ThemeMode? themeMode,
    AccentColor? accent,
    bool? onboardingDone,
    bool? exitConfirmation,
    bool? notifyDeadline,
    List<int>? deadlineLeads,
    bool? notifyKickoff,
    bool? notifyFavouriteOnly,
    bool? notifyResults,
    bool? autoRefreshLive,
    int? liveRefreshSeconds,
    bool? refreshOnLaunch,
    bool? dataSaver,
    bool? officialImages,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        accent: accent ?? this.accent,
        onboardingDone: onboardingDone ?? this.onboardingDone,
        exitConfirmation: exitConfirmation ?? this.exitConfirmation,
        notifyDeadline: notifyDeadline ?? this.notifyDeadline,
        deadlineLeads: deadlineLeads ?? this.deadlineLeads,
        notifyKickoff: notifyKickoff ?? this.notifyKickoff,
        notifyFavouriteOnly: notifyFavouriteOnly ?? this.notifyFavouriteOnly,
        notifyResults: notifyResults ?? this.notifyResults,
        autoRefreshLive: autoRefreshLive ?? this.autoRefreshLive,
        liveRefreshSeconds: liveRefreshSeconds ?? this.liveRefreshSeconds,
        refreshOnLaunch: refreshOnLaunch ?? this.refreshOnLaunch,
        dataSaver: dataSaver ?? this.dataSaver,
        officialImages: officialImages ?? this.officialImages,
      );

  static AppSettings load(KeyValueStore s) {
    const d = AppSettings();
    final mode = s.get<int>(_K.theme) ?? 0;
    // The 2026 redesign is built around the blue + lime palette: move every
    // install to it once; later choices are kept.
    final redesigned = s.get<bool>(_K.design2) ?? false;
    final accent = redesigned ? (s.get<int>(_K.accent) ?? d.accent.index) : d.accent.index;
    return AppSettings(
      themeMode: ThemeMode.values[mode.clamp(0, ThemeMode.values.length - 1)],
      accent: AccentColor.values[accent.clamp(0, AccentColor.values.length - 1)],
      onboardingDone: s.get<bool>(_K.onboarding) ?? d.onboardingDone,
      exitConfirmation: s.get<bool>(_K.exit) ?? d.exitConfirmation,
      notifyDeadline: s.get<bool>(_K.nDeadline) ?? d.notifyDeadline,
      deadlineLeads: _leads(s),
      notifyKickoff: s.get<bool>(_K.nKickoff) ?? d.notifyKickoff,
      notifyFavouriteOnly: s.get<bool>(_K.nFav) ?? d.notifyFavouriteOnly,
      notifyResults: s.get<bool>(_K.nResults) ?? d.notifyResults,
      autoRefreshLive: s.get<bool>(_K.autoLive) ?? d.autoRefreshLive,
      liveRefreshSeconds: s.get<int>(_K.liveSecs) ?? d.liveRefreshSeconds,
      refreshOnLaunch: s.get<bool>(_K.refreshLaunch) ?? d.refreshOnLaunch,
      dataSaver: s.get<bool>(_K.dataSaver) ?? d.dataSaver,
      officialImages: s.get<bool>(_K.images) ?? d.officialImages,
    );
  }

  static List<int> _leads(KeyValueStore s) {
    final raw = s.get<String>(_K.nLeads);
    if (raw != null) {
      return [
        for (final p in raw.split(','))
          if (int.tryParse(p) case final v? when v > 0) v
      ];
    }
    // Before multi-reminders there was a single lead time: keep it.
    final old = s.get<int>(_K.nLead);
    return {...defaultDeadlineLeads, ?old}.toList();
  }

  Future<void> save(KeyValueStore s) async {
    await s.set(_K.theme, ThemeMode.values.indexOf(themeMode));
    await s.set(_K.accent, accent.index);
    await s.set(_K.design2, true);
    await s.set(_K.onboarding, onboardingDone);
    await s.set(_K.exit, exitConfirmation);
    await s.set(_K.nDeadline, notifyDeadline);
    await s.set(_K.nLeads, ({...deadlineLeads}.toList()..sort()).join(','));
    await s.set(_K.nKickoff, notifyKickoff);
    await s.set(_K.nFav, notifyFavouriteOnly);
    await s.set(_K.nResults, notifyResults);
    await s.set(_K.autoLive, autoRefreshLive);
    await s.set(_K.liveSecs, liveRefreshSeconds);
    await s.set(_K.refreshLaunch, refreshOnLaunch);
    await s.set(_K.dataSaver, dataSaver);
    await s.set(_K.images, officialImages);
  }
}

abstract final class _K {
  static const theme = 'theme_mode';
  static const accent = 'accent';
  static const design2 = 'design_v2';
  static const onboarding = 'onboarding_done';
  static const exit = 'exit_confirmation';
  static const nDeadline = 'notify_deadline';
  static const nLead = 'notify_deadline_lead';
  static const nLeads = 'notify_deadline_leads';
  static const nKickoff = 'notify_kickoff';
  static const nFav = 'notify_fav_only';
  static const nResults = 'notify_results';
  static const autoLive = 'auto_refresh_live';
  static const liveSecs = 'live_refresh_secs';
  static const refreshLaunch = 'refresh_on_launch';
  static const dataSaver = 'data_saver';
  static const images = 'official_images';
}

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final store = ref.read(keyValueStoreProvider);
    final s = AppSettings.load(store);
    if (store.get<bool>(_K.design2) != true) Future.microtask(() => s.save(store));
    return s;
  }

  Future<void> update(AppSettings Function(AppSettings s) change) async {
    state = change(state);
    await state.save(ref.read(keyValueStoreProvider));
  }

  Future<void> setThemeMode(ThemeMode m) => update((s) => s.copyWith(themeMode: m));
  Future<void> setAccent(AccentColor a) => update((s) => s.copyWith(accent: a));
  Future<void> completeOnboarding() => update((s) => s.copyWith(onboardingDone: true));
  Future<void> restartOnboarding() => update((s) => s.copyWith(onboardingDone: false));
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);
