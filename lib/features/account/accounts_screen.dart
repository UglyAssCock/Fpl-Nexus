import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../state/data_providers.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import 'login_webview_screen.dart';

String accountInitials(SavedAccount a) {
  final src = a.managerName.trim().isNotEmpty ? a.managerName : a.teamName;
  final parts = src.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '#';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

/// Reloads everything that belongs to the active account.
void invalidateAccountData(WidgetRef ref) {
  ref.invalidate(myEntryProvider);
  ref.invalidate(myHistoryProvider);
  ref.invalidate(myTeamProvider);
  ref.invalidate(mySquadProvider);
}

Future<void> switchAccount(BuildContext context, WidgetRef ref, SavedAccount a) async {
  await ref.read(sessionProvider.notifier).switchTo(a.managerId);
  invalidateAccountData(ref);
  if (context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Switched to ${a.title}')));
  }
}

/// Opens the official sign-in page to add (or re-authorise) an account.
Future<bool> signInAccount(BuildContext context, WidgetRef ref, {LoginMode mode = LoginMode.signIn}) async {
  final ok = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => LoginWebViewScreen(mode: mode)),
  );
  if (ok == true) {
    invalidateAccountData(ref);
    if (context.mounted) {
      final name = ref.read(sessionProvider).active?.title ?? 'your team';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Signed in · $name is now active.')));
    }
    return true;
  }
  return false;
}

/// Bottom sheet for one-tap switching between saved teams.
Future<void> showAccountSwitcher(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context, useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const _SwitcherSheet(),
  );
}

class _SwitcherSheet extends ConsumerWidget {
  const _SwitcherSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    final c = AppColors.of(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.s),
            child: Row(children: [
              Expanded(
                child: Text('Switch team', style: Theme.of(context).textTheme.titleLarge),
              ),
              Text('${s.accounts.length}/$kMaxAccounts', style: TextStyle(color: c.muted)),
            ]),
          ),
          Flexible(
            child: ListView(
              key: const Key('account_switcher'),
              shrinkWrap: true,
              children: [
                for (final a in s.accounts)
                  _AccountTile(
                    account: a,
                    active: a.managerId == s.managerId,
                    onTap: () async {
                      Navigator.pop(context);
                      if (a.managerId != s.managerId) await switchAccount(context, ref, a);
                    },
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          ListTile(
            key: const Key('switcher_add'),
            leading: const Icon(Icons.person_add_alt_1_rounded),
            title: const Text('Add a team'),
            enabled: s.canAddAccount,
            subtitle: s.canAddAccount ? null : const Text('Limit of $kMaxAccounts reached'),
            onTap: () {
              Navigator.pop(context);
              context.push('/connect');
            },
          ),
          ListTile(
            key: const Key('switcher_manage'),
            leading: const Icon(Icons.manage_accounts_rounded),
            title: const Text('Manage accounts'),
            onTap: () {
              Navigator.pop(context);
              context.push('/accounts');
            },
          ),
        ]),
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required this.account,
    required this.active,
    this.onTap,
    this.trailing,
  });

  final SavedAccount account;
  final bool active;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final a = account;
    return ListTile(
      key: Key('account_${a.managerId}'),
      onTap: onTap,
      selected: active,
      leading: Stack(clipBehavior: Clip.none, children: [
        InitialsAvatar(accountInitials(a), seed: '${a.managerId}', size: 40),
        if (active)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              decoration: BoxDecoration(color: scheme.surface, shape: BoxShape.circle),
              child: Icon(Icons.check_circle_rounded, size: 16, color: scheme.primary),
            ),
          ),
      ]),
      title: Text(a.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
        [if (a.managerName.isNotEmpty) a.managerName, 'ID ${a.managerId}'].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: trailing ??
          Pill(
            a.signedIn ? 'Signed in' : 'Read-only',
            dense: true,
            icon: a.signedIn ? Icons.verified_user_rounded : Icons.visibility_rounded,
            color: (a.signedIn ? c.success : c.muted).withValues(alpha: 0.14),
            textColor: a.signedIn ? c.success : c.muted,
          ),
    );
  }
}

/// Full account manager: switch, sign in / out per team, remove, reorder.
class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    final c = AppColors.of(context);
    final n = ref.read(sessionProvider.notifier);

    Future<void> act(SavedAccount a, String action) async {
      switch (action) {
        case 'switch':
          await switchAccount(context, ref, a);
        case 'signin':
          // Make it active first so the sign-in replaces its read-only link.
          if (a.managerId != s.managerId) await n.switchTo(a.managerId);
          if (context.mounted) await signInAccount(context, ref);
        case 'signout':
          if (a.managerId != s.managerId) await n.switchTo(a.managerId);
          await n.signOut();
          await clearWebSession();
          invalidateAccountData(ref);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Signed out of ${a.title}. It stays saved as read-only.')));
          }
        case 'remove':
          final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text('Remove ${a.title}?'),
              content: const Text(
                  'The team and any stored sign-in for it will be deleted from this device. You can add it again later.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                FilledButton(
                    key: const Key('confirm_remove'),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Remove')),
              ],
            ),
          );
          if (ok != true) return;
          await n.removeAccount(a.managerId);
          invalidateAccountData(ref);
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Accounts'),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: Gap.l),
              child: Text('${s.accounts.length}/$kMaxAccounts',
                  key: const Key('accounts_count'), style: TextStyle(color: c.muted)),
            ),
          ),
        ],
      ),
      floatingActionButton: s.canAddAccount
          ? FloatingActionButton.extended(
              key: const Key('add_account'),
              onPressed: () => context.push('/connect'),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Add team'),
            )
          : null,
      body: s.accounts.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(Gap.xl),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.groups_2_rounded, size: 56, color: c.muted),
                  const SizedBox(height: Gap.m),
                  const Text('No teams saved yet',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                  const SizedBox(height: Gap.s),
                  Text(
                    'Add up to $kMaxAccounts FPL teams by Manager ID or by signing in, then switch between them in one tap.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.muted),
                  ),
                ]),
              ),
            )
          : ReorderableListView.builder(
              key: const Key('accounts_list'),
              padding: const EdgeInsets.only(bottom: 96),
              buildDefaultDragHandles: false,
              header: Padding(
                padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.m),
                child: Text(
                  'Tap a team to make it active. Each signed-in team keeps its own encrypted session; passwords are never stored. Drag to reorder.',
                  style: TextStyle(color: c.muted, fontSize: 12.5),
                ),
              ),
              itemCount: s.accounts.length,
              onReorderItem: (a, b) => n.reorder(a, b),
              itemBuilder: (context, i) {
                final a = s.accounts[i];
                final active = a.managerId == s.managerId;
                return Row(
                  key: ValueKey(a.managerId),
                  children: [
                    ReorderableDragStartListener(
                      index: i,
                      child: Padding(
                        padding: const EdgeInsets.only(left: Gap.s),
                        child: Icon(Icons.drag_indicator_rounded, color: c.muted),
                      ),
                    ),
                    Expanded(
                      child: _AccountTile(
                        account: a,
                        active: active,
                        onTap: active ? null : () => act(a, 'switch'),
                        trailing: PopupMenuButton<String>(
                          key: Key('account_menu_${a.managerId}'),
                          onSelected: (v) => act(a, v),
                          itemBuilder: (_) => [
                            if (!active) const PopupMenuItem(value: 'switch', child: Text('Make active')),
                            if (!a.signedIn)
                              const PopupMenuItem(value: 'signin', child: Text('Sign in for full access')),
                            if (a.signedIn) const PopupMenuItem(value: 'signout', child: Text('Sign out')),
                            PopupMenuItem(
                              value: 'remove',
                              child: Text('Remove', style: TextStyle(color: c.danger)),
                            ),
                          ],
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(
                              a.signedIn ? Icons.verified_user_rounded : Icons.visibility_rounded,
                              size: 18,
                              color: a.signedIn ? c.success : c.muted,
                            ),
                            const Icon(Icons.more_vert_rounded),
                          ]),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

/// Maps errors from adding an account to a friendly message.
String accountErrorMessage(Object e, int? id) {
  final err = ApiException.from(e);
  return err.kind == ApiErrorKind.notFound && id != null
      ? 'No FPL team was found with ID $id.'
      : err.message;
}
