import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../ads/ad_widgets.dart';
import '../../auth/auth_service.dart';
import '../../core/config/app_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/json.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';

/// Reads the session the official FPL web client stores after sign-in.
/// oidc-client-ts keeps the user under a key that starts with `oidc.user:`
/// (older builds used `user:<authority>:<client>`), in local or session
/// storage. Only the token fields are read; nothing else leaves the page.
const _tokenProbeJs = r'''
(function () {
  function find(store) {
    try {
      for (var i = 0; i < store.length; i++) {
        var k = store.key(i);
        if (k && (k.indexOf('oidc.user:') === 0 || k.indexOf('user:https://account.premierleague.com') === 0)) {
          var u = JSON.parse(store.getItem(k));
          if (u && u.access_token) {
            return JSON.stringify({
              access_token: u.access_token,
              refresh_token: u.refresh_token || null,
              expires_at: u.expires_at || null
            });
          }
        }
      }
    } catch (e) {}
    return '';
  }
  return find(window.localStorage) || find(window.sessionStorage) || '';
})();
''';

/// Official Premier League sign-in inside a web view.
///
/// The user types their credentials into the **official** login page; this
/// app never reads form fields, never injects scripts into the login domain
/// and never stores passwords. After the official site completes sign-in,
/// the resulting OAuth tokens are read from the FPL page and saved to
/// encrypted storage.
class LoginWebViewScreen extends ConsumerStatefulWidget {
  const LoginWebViewScreen({super.key});

  @override
  ConsumerState<LoginWebViewScreen> createState() => _LoginWebViewScreenState();
}

class _LoginWebViewScreenState extends ConsumerState<LoginWebViewScreen> {
  late final WebViewController _controller;
  Timer? _poll;
  int _progress = 0;
  String _host = '';
  bool _completing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) => setState(() => _progress = p),
        onUrlChange: (c) => _onUrl(c.url),
        onPageStarted: _onUrl,
        onPageFinished: (url) {
          _onUrl(url);
          _probe();
        },
        onNavigationRequest: (req) {
          final uri = Uri.tryParse(req.url);
          if (uri == null) return NavigationDecision.prevent;
          if (uri.scheme != 'https' && uri.scheme != 'about') return NavigationDecision.prevent;
          final allowed = PlAuthConfig.allowedLoginHosts.any(
              (h) => uri.host == h || uri.host.endsWith('.premierleague.com'));
          return allowed ? NavigationDecision.navigate : NavigationDecision.prevent;
        },
      ));
    // Start from a clean web session so any account can sign in (the app
    // keeps its own encrypted tokens and never relies on web cookies).
    clearWebSession().whenComplete(() {
      if (mounted) _controller.loadRequest(Uri.parse(PlAuthConfig.loginStartUrl));
    });
    _poll = Timer.periodic(const Duration(milliseconds: 1500), (_) => _probe());
  }

  void _onUrl(String? url) {
    final h = Uri.tryParse(url ?? '')?.host ?? '';
    if (h != _host && mounted) setState(() => _host = h);
  }

  Future<void> _probe() async {
    if (_completing || !mounted) return;
    // Only read storage on the FPL game domain — never on the login page.
    if (_host != 'fantasy.premierleague.com') return;
    try {
      final raw = await _controller.runJavaScriptReturningResult(_tokenProbeJs);
      var s = raw is String ? raw : raw.toString();
      if (s.startsWith('"')) s = jsonDecode(s) as String;
      if (s.isEmpty || s == 'null') return;
      final tokens = AuthTokens.fromOidcUser(asMap(jsonDecode(s)));
      if (tokens == null) return;
      await _complete(tokens);
    } catch (_) {
      // Page not ready yet; try again on the next tick.
    }
  }

  Future<void> _complete(AuthTokens tokens) async {
    setState(() {
      _completing = true;
      _error = null;
    });
    _poll?.cancel();
    try {
      await ref.read(sessionProvider.notifier).completeSignIn(tokens);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _completing = false;
        _error = ApiException.from(e).message;
      });
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final secure = _host.endsWith('premierleague.com');
    return ProtectedFlow(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Premier League sign-in'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(30),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.l),
                child: Row(children: [
                  Icon(secure ? Icons.lock_rounded : Icons.public_rounded,
                      size: 14, color: secure ? c.success : c.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(_host.isEmpty ? 'Loading…' : _host,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: c.muted, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
              const SizedBox(height: 6),
              if (_progress < 100) LinearProgressIndicator(value: _progress / 100, minHeight: 2)
              else const SizedBox(height: 2),
            ]),
          ),
          actions: [
            IconButton(
              tooltip: 'Reload',
              onPressed: () => _controller.reload(),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: Stack(children: [
          WebViewWidget(controller: _controller),
          if (_completing)
            Container(
              color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.9),
              alignment: Alignment.center,
              child: const Column(mainAxisSize: MainAxisSize.min, children: [
                CircularProgressIndicator(),
                SizedBox(height: Gap.l),
                Text('Signing you in…', style: TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
        ]),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.all(Gap.m),
            color: Theme.of(context).colorScheme.surface,
            child: Text(
              _error ??
                  'Sign in on the official page above. ${AppConfig.appName} never sees your password — only a secure session token is stored on this device.',
              style: TextStyle(fontSize: 12, color: _error != null ? c.danger : c.muted),
            ),
          ),
        ),
      ),
    );
  }
}

/// Clears cookies and web storage left by the login web view.
Future<void> clearWebSession() async {
  try {
    await WebViewCookieManager().clearCookies();
    await WebViewController().clearLocalStorage();
  } catch (_) {}
}
