import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/brand.dart';

/// In-app About, Privacy policy and Terms. If a hosted privacy policy URL is
/// configured (`--dart-define=PRIVACY_POLICY_URL=...`) a link to it is shown
/// too — Google Play requires a public URL in the store listing.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.doc});
  final String doc;

  @override
  Widget build(BuildContext context) {
    final (title, sections) = switch (doc) {
      'privacy' => ('Privacy policy', _privacy),
      'terms' => ('Terms of use', _terms),
      _ => ('About ${AppConfig.appName}', _about),
    };
    final c = AppColors.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.xxl),
        children: [
          if (doc == 'about') ...[
            const Center(child: BrandMark(size: 72)),
            const SizedBox(height: Gap.m),
            Center(child: Text(AppConfig.appName, textAlign: TextAlign.center, style: t.headlineSmall)),
            Center(child: Text(AppConfig.tagline, style: TextStyle(color: c.muted))),
            const SizedBox(height: Gap.xl),
          ],
          Container(
            padding: const EdgeInsets.all(Gap.l),
            decoration: BoxDecoration(
              color: c.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(Gap.radiusS),
            ),
            child: Text(AppConfig.disclaimer, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          for (final s in sections) ...[
            const SizedBox(height: Gap.l),
            Text(s.$1, style: t.titleMedium),
            const SizedBox(height: Gap.s),
            Text(s.$2, style: const TextStyle(height: 1.45)),
          ],
          if (doc == 'privacy' && AppConfig.privacyPolicyUrl.isNotEmpty) ...[
            const SizedBox(height: Gap.l),
            OutlinedButton.icon(
              onPressed: () => launchUrl(Uri.parse(AppConfig.privacyPolicyUrl),
                  mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text('Read the full policy online'),
            ),
          ],
          if (AppConfig.supportEmail.isNotEmpty) ...[
            const SizedBox(height: Gap.l),
            TextButton.icon(
              onPressed: () => launchUrl(Uri(scheme: 'mailto', path: AppConfig.supportEmail)),
              icon: const Icon(Icons.mail_outline_rounded),
              label: Text('Contact: ${AppConfig.supportEmail}'),
            ),
          ],
        ],
      ),
    );
  }
}

const _about = [
  (
    'What this app is',
    '${AppConfig.appName} is a companion for managing and analysing a fantasy football team. '
        'It reads the publicly available Fantasy Premier League game data and, if you choose to sign in, '
        'lets you manage your own team through the official game.'
  ),
  (
    'Where the data comes from',
    'Players, fixtures, scores, prices and league tables are fetched directly from the official '
        'Fantasy Premier League service. Figures marked as calculated (for example points per million, '
        'projected bonus or fixture difficulty averages) are computed on your device and are not official.'
  ),
  (
    'Names and marks',
    'Club, player and competition names are used only to identify real-world data. '
        'No official logos, kits or other protected artwork are included; club colours and shirts are drawn generically.'
  ),
];

const _privacy = [
  (
    'Summary',
    'There are no ${AppConfig.appName} servers. Your data stays on your device and is exchanged only '
        'with the official Fantasy Premier League service, and with Google for advertising.'
  ),
  (
    'Your account',
    'If you sign in, you enter your credentials on the official Premier League login page. '
        'This app never sees or stores your password. The session token issued after sign-in is stored '
        'encrypted with the Android Keystore and is deleted when you log out. You can also use the app with only '
        'your public Manager ID.'
  ),
  (
    'Data stored on your device',
    'Settings, your linked Manager ID and cached game data are stored locally so the app works offline. '
        'Clearing the cache or uninstalling the app removes them. App data is excluded from cloud backups.'
  ),
  (
    'Advertising',
    'The app shows ads served by Google AdMob. In regions where consent is required you are asked for it '
        'before personalised ads are shown, and you can change your choice in Settings → Ad privacy choices. '
        'Google may use the advertising ID and device information as described in Google\'s own privacy policy.'
  ),
  (
    'Notifications',
    'Reminders are scheduled locally on your device. No notification data is sent anywhere.'
  ),
  (
    'Children',
    'The app is not directed at children under 13.'
  ),
];

const _terms = [
  (
    'Independent service',
    'The app is provided as-is by an independent developer. It depends on the official game service, '
        'which may change or become unavailable at any time.'
  ),
  (
    'Your actions',
    'Transfers, line-up changes and chip activations are sent to the official game and are subject to its rules. '
        'The app only reports a change as done after the official service confirms it. Always check important '
        'changes before the deadline.'
  ),
  (
    'Estimates',
    'Projected and calculated figures are estimates for information only and may differ from official results.'
  ),
  (
    'Fair use',
    'Do not use the app to overload, scrape or misuse the official service.'
  ),
];
