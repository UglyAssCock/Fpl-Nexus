import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/entry.dart';
import '../../state/data_providers.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import 'login_webview_screen.dart';

/// Extracts a Manager ID from a number or a pasted FPL URL such as
/// `https://fantasy.premierleague.com/entry/1234567/event/12`.
int? parseManagerInput(String input) {
  final t = input.trim();
  final direct = int.tryParse(t);
  if (direct != null) return direct > 0 ? direct : null;
  final m = RegExp(r'entry/(\d+)').firstMatch(t);
  return m == null ? null : int.tryParse(m.group(1)!);
}

class ConnectScreen extends ConsumerStatefulWidget {
  const ConnectScreen({super.key});

  @override
  ConsumerState<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends ConsumerState<ConnectScreen> {
  final _id = TextEditingController();
  bool _busy = false;
  String? _error;
  Entry? _linked;

  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  Future<void> _link() async {
    final id = parseManagerInput(_id.text);
    if (id == null) {
      setState(() => _error = 'Enter your numeric Manager ID or paste your FPL points page link.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final e = await ref.read(sessionProvider.notifier).linkManager(id);
      ref.invalidate(myEntryProvider);
      ref.invalidate(myHistoryProvider);
      ref.invalidate(mySquadProvider);
      setState(() => _linked = e);
    } catch (e) {
      final err = ApiException.from(e);
      setState(() => _error = err.kind == ApiErrorKind.notFound
          ? 'No FPL team was found with ID $id.'
          : err.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signIn() async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const LoginWebViewScreen()),
    );
    if (ok == true && mounted) {
      ref.invalidate(myEntryProvider);
      ref.invalidate(myHistoryProvider);
      ref.invalidate(myTeamProvider);
      ref.invalidate(mySquadProvider);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Signed in with your Premier League account.')));
      context.pop();
    }
  }

  Future<void> _signOut({bool forget = false}) async {
    await ref.read(sessionProvider.notifier).signOut(forgetManager: forget);
    await clearWebSession();
    ref.invalidate(myEntryProvider);
    ref.invalidate(myHistoryProvider);
    ref.invalidate(myTeamProvider);
    ref.invalidate(mySquadProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(forget ? 'Disconnected.' : 'Signed out.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final entry = ref.watch(myEntryProvider).value?.data;
    final t = Theme.of(context).textTheme;
    final c = AppColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Connect your team')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
        children: [
          if (session.hasManager)
            AppCard(
              borderColor: scheme.primary.withValues(alpha: 0.5),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(session.signedIn ? Icons.verified_user_rounded : Icons.link_rounded, color: scheme.primary),
                  const SizedBox(width: Gap.s),
                  Expanded(
                    child: Text(session.signedIn ? 'Signed in' : 'Manager ID linked (read-only)',
                        style: t.titleMedium),
                  ),
                ]),
                const SizedBox(height: Gap.s),
                Text(
                  entry == null
                      ? 'Manager ID ${session.managerId}'
                      : '${entry.teamName} · ${entry.managerName} · ID ${entry.id}',
                  style: TextStyle(color: c.muted),
                ),
                const SizedBox(height: Gap.m),
                Wrap(spacing: Gap.s, children: [
                  if (session.signedIn)
                    OutlinedButton(onPressed: () => _signOut(), child: const Text('Sign out')),
                  OutlinedButton(
                    onPressed: () => _signOut(forget: true),
                    child: const Text('Disconnect team'),
                  ),
                ]),
              ]),
            ),
          const SectionHeader('Option 1 · Manager ID', subtitle: 'Read-only. Quick and needs no password.'),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                'Find your ID on the FPL website: open “Points” — the number after /entry/ in the address is your Manager ID. You can paste the whole link.',
                style: TextStyle(color: c.muted, fontSize: 13),
              ),
              const SizedBox(height: Gap.m),
              TextField(
                key: const Key('manager_id_field'),
                controller: _id,
                keyboardType: TextInputType.url,
                inputFormatters: [LengthLimitingTextInputFormatter(120)],
                decoration: InputDecoration(
                  hintText: 'e.g. 1234567',
                  prefixIcon: const Icon(Icons.badge_outlined),
                  errorText: _error,
                  errorMaxLines: 3,
                ),
                onSubmitted: (_) => _link(),
              ),
              const SizedBox(height: Gap.m),
              FilledButton(
                key: const Key('link_manager'),
                onPressed: _busy ? null : _link,
                child: _busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Link Manager ID'),
              ),
              if (_linked != null) ...[
                const SizedBox(height: Gap.m),
                Row(children: [
                  Icon(Icons.check_circle_rounded, color: c.success),
                  const SizedBox(width: Gap.s),
                  Expanded(child: Text('Linked ${_linked!.teamName} (${_linked!.managerName}).')),
                  TextButton(onPressed: () => context.go('/home'), child: const Text('Done')),
                ]),
              ],
            ]),
          ),
          const SectionHeader('Option 2 · Premier League account',
              subtitle: 'Full access: transfers, captaincy, bench and chips.'),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final line in const [
                (Icons.lock_outline_rounded, 'You sign in on the official Premier League page. Your password is never seen or stored by this app.'),
                (Icons.key_rounded, 'Only a session token is kept, encrypted with the Android Keystore. Sign out at any time to delete it.'),
                (Icons.verified_rounded, 'Changes are sent to the official game and only reported as done once FPL confirms them.'),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.m),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(line.$1, size: 20, color: scheme.primary),
                    const SizedBox(width: Gap.m),
                    Expanded(child: Text(line.$2, style: const TextStyle(fontSize: 13.5))),
                  ]),
                ),
              FilledButton.icon(
                key: const Key('sign_in_pl'),
                onPressed: session.signedIn ? null : _signIn,
                icon: const Icon(Icons.login_rounded),
                label: Text(session.signedIn ? 'Already signed in' : 'Sign in on the official page'),
              ),
            ]),
          ),
          const SizedBox(height: Gap.l),
          Text(AppConfig.disclaimer,
              textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: c.muted)),
        ],
      ),
    );
  }
}
