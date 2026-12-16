import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../ads/ad_providers.dart';
import '../../core/config/app_config.dart';
import '../../core/utils/format.dart';
import '../../notifications/notification_service.dart';
import '../../notifications/reminder_sync.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../state/session.dart';
import '../../state/settings.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../account/login_webview_screen.dart';

final _packageInfoProvider = FutureProvider<PackageInfo>((ref) => PackageInfo.fromPlatform());
final _cacheSizeProvider = FutureProvider.autoDispose<int>((ref) => ref.watch(cacheStoreProvider).sizeBytes());

/// Opens the Play Store listing: the Play Store app first, then the web page.
Future<bool> openStoreListing() async {
  try {
    if (await launchUrl(Uri.parse(AppConfig.playStoreMarketUrl), mode: LaunchMode.externalApplication)) {
      return true;
    }
  } catch (_) {}
  try {
    return await launchUrl(Uri.parse(AppConfig.playStoreWebUrl), mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final session = ref.watch(sessionProvider);
    final entry = ref.watch(myEntryProvider).value?.data;
    final c = AppColors.of(context);
    final ads = ref.watch(adManagerProvider);
    final info = ref.watch(_packageInfoProvider).value;

    Future<void> enableNotify(AppSettings Function(AppSettings) change, bool on) async {
      if (on) {
        final granted = await NotificationService.instance.requestPermission();
        if (!granted) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Notifications are blocked. Allow them in Android settings to get reminders.'),
            ));
          }
          return;
        }
      }
      await n.update(change);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
        children: [
          // ---------------------------------------------------------------- Appearance
          const SectionHeader('Appearance'),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Theme · المظهر', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: Gap.m),
              SegmentedButton<ThemeMode>(
                key: const Key('theme_selector'),
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                      value: ThemeMode.system,
                      icon: Icon(Icons.brightness_auto_rounded),
                      label: Text('System', key: Key('theme_system'))),
                  ButtonSegment(
                      value: ThemeMode.light,
                      icon: Icon(Icons.light_mode_rounded),
                      label: Text('Light', key: Key('theme_light'))),
                  ButtonSegment(
                      value: ThemeMode.dark,
                      icon: Icon(Icons.dark_mode_rounded),
                      label: Text('Dark', key: Key('theme_dark'))),
                ],
                selected: {s.themeMode},
                onSelectionChanged: (v) => n.setThemeMode(v.first),
              ),
              const SizedBox(height: Gap.s),
              Text(
                switch (s.themeMode) {
                  ThemeMode.system => 'تلقائي حسب النظام — follows your device setting',
                  ThemeMode.light => 'فاتح — always light',
                  ThemeMode.dark => 'داكن — always dark',
                },
                style: TextStyle(color: c.muted, fontSize: 12.5),
              ),
              const SizedBox(height: Gap.l),
              const Text('Accent colour', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: Gap.m),
              Wrap(spacing: Gap.m, runSpacing: Gap.m, children: [
                for (final a in AccentColor.values)
                  Tooltip(
                    message: a.label,
                    child: InkWell(
                      key: Key('accent_${a.name}'),
                      customBorder: const CircleBorder(),
                      onTap: () => n.setAccent(a),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: a.color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: s.accent == a ? Theme.of(context).colorScheme.onSurface : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: s.accent == a
                            ? Icon(Icons.check_rounded, color: AppTheme.onColor(a.color), size: 20)
                            : null,
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: Gap.s),
              Text(s.accent.label, style: TextStyle(color: c.muted, fontSize: 12.5)),
            ]),
          ),

          // ---------------------------------------------------------------- Account
          const SectionHeader('Account'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              ListTile(
                leading: Icon(session.signedIn ? Icons.verified_user_rounded : Icons.person_outline_rounded),
                title: Text(entry?.teamName ??
                    (session.hasManager ? 'Manager ${session.managerId}' : 'No team connected')),
                subtitle: Text(switch (session.mode) {
                  SessionMode.signedIn => 'Signed in with Premier League account${entry != null ? ' · ${entry.managerName}' : ''}',
                  SessionMode.manager => 'Read-only via Manager ID',
                  SessionMode.none => 'Link a Manager ID or sign in',
                }),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/connect'),
              ),
              ListTile(
                key: const Key('manage_accounts'),
                leading: const Icon(Icons.manage_accounts_rounded),
                title: const Text('Accounts'),
                subtitle: Text('${session.accounts.length} of $kMaxAccounts teams saved · switch, sign in, remove'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/accounts'),
              ),
              if (session.signedIn)
                ListTile(
                  key: const Key('sign_out'),
                  leading: Icon(Icons.logout_rounded, color: c.danger),
                  title: Text('Log out', style: TextStyle(color: c.danger)),
                  subtitle: const Text('Deletes the stored session token from this device'),
                  onTap: () async {
                    final ok = await _confirm(context, 'Log out?',
                        'Your session token will be deleted. You can keep browsing with your Manager ID.', 'Log out');
                    if (!ok) return;
                    await ref.read(sessionProvider.notifier).signOut();
                    await clearWebSession();
                    ref.invalidate(myTeamProvider);
                    ref.invalidate(mySquadProvider);
                  },
                ),
              if (session.hasManager)
                ListTile(
                  leading: const Icon(Icons.link_off_rounded),
                  title: const Text('Remove active team'),
                  subtitle: const Text('Forget this team and its sign-in on this device'),
                  onTap: () async {
                    final ok = await _confirm(context, 'Remove active team?',
                        'This team and any session for it will be removed from this device. Other saved teams stay.', 'Remove');
                    if (!ok) return;
                    await ref.read(sessionProvider.notifier).signOut(forgetManager: true);
                    await clearWebSession();
                    ref.invalidate(myEntryProvider);
                    ref.invalidate(myHistoryProvider);
                    ref.invalidate(myTeamProvider);
                    ref.invalidate(mySquadProvider);
                  },
                ),
            ]),
          ),

          // ---------------------------------------------------------------- Notifications
          const SectionHeader('Notifications', subtitle: 'Local reminders built from official deadlines and kickoffs'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              SwitchListTile(
                key: const Key('notify_deadline'),
                secondary: const Icon(Icons.alarm_rounded),
                title: const Text('Deadline reminders'),
                subtitle: Text(s.deadlineLeads.isEmpty
                    ? 'No reminder times selected'
                    : '${(s.deadlineLeads.toList()..sort((a, b) => b.compareTo(a))).map(_lead).join(' · ')} before each deadline'),
                value: s.notifyDeadline,
                onChanged: (v) => enableNotify((x) => x.copyWith(notifyDeadline: v), v),
              ),
              if (s.notifyDeadline)
                Padding(
                  padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.m),
                  child: Wrap(spacing: Gap.s, runSpacing: Gap.xs, children: [
                    for (final m in AppSettings.defaultDeadlineLeads)
                      FilterChip(
                        key: Key('lead_$m'),
                        label: Text('${_lead(m)} before'),
                        selected: s.deadlineLeads.contains(m),
                        onSelected: (on) => n.update((x) => x.copyWith(
                            deadlineLeads: on
                                ? [...x.deadlineLeads, m]
                                : x.deadlineLeads.where((v) => v != m).toList())),
                      ),
                    for (final m in s.customDeadlineLeads)
                      InputChip(
                        key: Key('lead_custom_$m'),
                        label: Text('${_lead(m)} before'),
                        selected: true,
                        onDeleted: () => n.update((x) => x.copyWith(
                            deadlineLeads: x.deadlineLeads.where((v) => v != m).toList())),
                      ),
                    if (s.customDeadlineLeads.length < 5)
                      ActionChip(
                        key: const Key('lead_add_custom'),
                        avatar: const Icon(Icons.add_alarm_rounded, size: 18),
                        label: const Text('Custom'),
                        onPressed: () async {
                          final h = await _pickHours(context);
                          if (h == null) return;
                          await n.update((x) => x.copyWith(
                              deadlineLeads: {...x.deadlineLeads, h * 60}.toList()));
                        },
                      ),
                  ]),
                ),
              SwitchListTile(
                key: const Key('notify_kickoff'),
                secondary: const Icon(Icons.sports_soccer_rounded),
                title: const Text('Kickoff alerts'),
                subtitle: const Text('30 minutes before a match starts'),
                value: s.notifyKickoff,
                onChanged: (v) => enableNotify((x) => x.copyWith(notifyKickoff: v), v),
              ),
              if (s.notifyKickoff)
                SwitchListTile(
                  secondary: const SizedBox(width: 24),
                  title: const Text('Only my favourite club'),
                  subtitle: Text(entry?.favouriteTeam == null
                      ? 'Set a favourite club on FPL to use this'
                      : 'Skip other matches'),
                  value: s.notifyFavouriteOnly,
                  onChanged: (v) => n.update((x) => x.copyWith(notifyFavouriteOnly: v)),
                ),
              SwitchListTile(
                key: const Key('notify_results'),
                secondary: const Icon(Icons.flag_rounded),
                title: const Text('Gameweek wrap-up'),
                subtitle: const Text('A nudge to check your score after the last match'),
                value: s.notifyResults,
                onChanged: (v) => enableNotify((x) => x.copyWith(notifyResults: v), v),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.m),
                child: Builder(builder: (context) {
                  final count = ref.watch(reminderSyncProvider).value;
                  return Text(
                    count == null || count == 0
                        ? 'No reminders scheduled.'
                        : '$count reminder${count == 1 ? '' : 's'} scheduled.',
                    style: TextStyle(color: c.muted, fontSize: 12),
                  );
                }),
              ),
            ]),
          ),

          // ---------------------------------------------------------------- Data & refresh
          const SectionHeader('Data & refresh'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              SwitchListTile(
                secondary: const Icon(Icons.sync_rounded),
                title: const Text('Refresh on launch'),
                subtitle: const Text('Fetch the latest data each time the app opens'),
                value: s.refreshOnLaunch,
                onChanged: (v) => n.update((x) => x.copyWith(refreshOnLaunch: v)),
              ),
              SwitchListTile(
                key: const Key('auto_refresh_live'),
                secondary: const Icon(Icons.sensors_rounded),
                title: const Text('Auto-refresh live scores'),
                subtitle: Text('Every ${s.liveRefreshSeconds} s while matches are in play'),
                value: s.autoRefreshLive,
                onChanged: (v) => n.update((x) => x.copyWith(autoRefreshLive: v)),
              ),
              if (s.autoRefreshLive)
                Padding(
                  padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.m),
                  child: Wrap(spacing: Gap.s, children: [
                    for (final sec in const [30, 60, 120, 300])
                      ChoiceChip(
                        label: Text(sec < 60 ? '${sec}s' : '${sec ~/ 60} min'),
                        selected: s.liveRefreshSeconds == sec,
                        onSelected: (_) => n.update((x) => x.copyWith(liveRefreshSeconds: sec)),
                      ),
                  ]),
                ),
              SwitchListTile(
                secondary: const Icon(Icons.data_saver_on_rounded),
                title: const Text('Data saver'),
                subtitle: const Text('Keep cached data 3× longer, refresh live scores at most every 2 min, skip refresh on launch'),
                value: s.dataSaver,
                onChanged: (v) => n.update((x) => x.copyWith(dataSaver: v)),
              ),
              SwitchListTile(
                key: const Key('official_images_toggle'),
                secondary: const Icon(Icons.image_outlined),
                title: const Text('Official images'),
                subtitle: const Text('Club badges, current kits and player photos from the official FPL image servers'),
                value: s.officialImages,
                onChanged: (v) => n.update((x) => x.copyWith(officialImages: v)),
              ),
              ListTile(
                key: const Key('clear_cache'),
                leading: const Icon(Icons.cleaning_services_rounded),
                title: const Text('Clear cache'),
                subtitle: Text(ref.watch(_cacheSizeProvider).when(
                      data: (b) => '${Fmt.bytes(b)} of saved FPL data',
                      loading: () => 'Calculating…',
                      error: (_, _) => 'Saved FPL data',
                    )),
                onTap: () async {
                  final ok = await _confirm(context, 'Clear cache?',
                      'Saved FPL data will be removed and downloaded again when needed. Your settings and account stay.',
                      'Clear');
                  if (!ok) return;
                  await ref.read(repositoryProvider).clearCache();
                  try {
                    await DefaultCacheManager().emptyCache();
                  } catch (_) {
                    // Image cache unavailable (e.g. storage error): nothing to clear.
                  }
                  ref.invalidate(_cacheSizeProvider);
                  ref.invalidate(bootstrapProvider);
                  ref.invalidate(fixturesProvider);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cache cleared.')));
                  }
                },
              ),
            ]),
          ),

          // ---------------------------------------------------------------- Behaviour
          const SectionHeader('Behaviour'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              SwitchListTile(
                key: const Key('exit_confirmation_toggle'),
                secondary: const Icon(Icons.exit_to_app_rounded),
                title: const Text('Confirm before exiting'),
                subtitle: const Text('هل تريد الخروج من التطبيق؟ — ask before closing from Home'),
                value: s.exitConfirmation,
                onChanged: (v) => n.update((x) => x.copyWith(exitConfirmation: v)),
              ),
              ListTile(
                key: const Key('restart_onboarding'),
                leading: const Icon(Icons.slideshow_rounded),
                title: const Text('Show introduction again'),
                subtitle: const Text('Replay the welcome tour'),
                onTap: () async {
                  await n.restartOnboarding();
                  if (context.mounted) context.go('/onboarding');
                },
              ),
              if (ads.privacyOptionsRequired)
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Ad privacy choices'),
                  subtitle: const Text('Review or change your consent'),
                  onTap: ads.showPrivacyOptions,
                ),
            ]),
          ),

          // ---------------------------------------------------------------- About
          const SectionHeader('About'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              ListTile(
                key: const Key('rate_app'),
                leading: const Icon(Icons.star_rate_rounded),
                title: const Text('تقييم التطبيق · Rate the app'),
                subtitle: const Text('Leave a review on Google Play'),
                onTap: () async {
                  final ok = await openStoreListing();
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Could not open Google Play on this device.')));
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: Text('About ${AppConfig.appName}'),
                onTap: () => context.push('/legal/about'),
              ),
              ListTile(
                leading: const Icon(Icons.shield_outlined),
                title: const Text('Privacy policy'),
                onTap: () => context.push('/legal/privacy'),
              ),
              ListTile(
                leading: const Icon(Icons.gavel_rounded),
                title: const Text('Terms of use'),
                onTap: () => context.push('/legal/terms'),
              ),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('Open-source licences'),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: AppConfig.appName,
                  applicationVersion: info?.version,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.tag_rounded),
                title: const Text('Version'),
                trailing: Text(info == null ? '…' : '${info.version} (${info.buildNumber})',
                    style: TextStyle(color: c.muted)),
              ),
            ]),
          ),
          const SizedBox(height: Gap.xl),
          Text(AppConfig.disclaimer,
              textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: c.muted)),
        ],
      ),
    );
  }

  static String _lead(int m) => m % 1440 == 0 && m > 1440
      ? '${m ~/ 1440} days'
      : m >= 60
          ? '${m ~/ 60} h${m % 60 == 0 ? '' : ' ${m % 60} min'}'
          : '$m min';

  /// Asks for a custom reminder: whole hours before the deadline (1–72).
  static Future<int?> _pickHours(BuildContext context) {
    var hours = 6;
    return showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Custom reminder'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$hours hour${hours == 1 ? '' : 's'} before the deadline',
                key: const Key('custom_hours_label'),
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            Slider(
              key: const Key('custom_hours_slider'),
              value: hours.toDouble(),
              min: 1,
              max: 72,
              divisions: 71,
              label: '$hours h',
              onChanged: (v) => set(() => hours = v.round()),
            ),
            Wrap(spacing: 6, children: [
              for (final q in const [1, 3, 6, 12, 36, 48])
                ChoiceChip(
                  label: Text('$q h'),
                  selected: hours == q,
                  onSelected: (_) => set(() => hours = q),
                ),
            ]),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
                key: const Key('custom_hours_save'),
                onPressed: () => Navigator.pop(ctx, hours),
                child: const Text('Add reminder')),
          ],
        ),
      ),
    );
  }

  static Future<bool> _confirm(BuildContext context, String title, String body, String action) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(action)),
        ],
      ),
    );
    return r ?? false;
  }
}
