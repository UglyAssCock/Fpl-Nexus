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

/// On the FPL game page (never the login domain): opens the official
/// sign-in so the user lands straight on the Premier League form instead
/// of the FPL home page. Returns 'clicked' when a sign-in control was found.
const _openLoginJs = r'''
(function () {
  var els = Array.prototype.slice.call(document.querySelectorAll('a,button'));
  var re = /^\s*(sign in|log in|login)\s*$/i;
  for (var i = 0; i < els.length; i++) {
    var t = (els[i].innerText || els[i].textContent || '').trim();
    var h = (els[i].getAttribute('href') || '');
    if (re.test(t) || /\/login/i.test(h)) { els[i].click(); return 'clicked'; }
  }
  return '';
})();
''';

/// Whether the web view should help the user to the sign-in or the
/// registration part of the official Premier League account page.
enum LoginMode { signIn, signUp }

/// Official Premier League sign-in inside a web view.
///
/// The user types their credentials into the **official** login page; this
/// app never reads form fields, never injects scripts into the login domain
/// and never stores passwords. After the official site completes sign-in,
/// the resulting OAuth tokens are read from the FPL page and saved to
/// encrypted storage.
class LoginWebViewScreen extends ConsumerStatefulWidget {
  const LoginWebViewScreen({super.key, this.mode = LoginMode.signIn});
  final LoginMode mode;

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
  late LoginMode _mode = widget.mode;

  /// Covers the FPL home page while the app opens the official form, so
  /// the user goes straight to the sign-in fields.
  bool _opening = true;
  int _openTries = 0;
  Timer? _reveal;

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
          _openOfficialForm();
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
    // Never hide the page for long: if the form does not open, show it.
    _reveal = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => _opening = false);
    });
  }

  void _onUrl(String? url) {
    final h = Uri.tryParse(url ?? '')?.host ?? '';
    if (h != _host && mounted) {
      setState(() {
        _host = h;
        // Reached the official login page: show it.
        if (h != 'fantasy.premierleague.com' && h.isNotEmpty) _opening = false;
      });
    }
  }

  Future<void> _openOfficialForm() async {
    if (!_opening || _completing || _host != 'fantasy.premierleague.com' || _openTries >= 4) return;
    _openTries++;
    try {
      final r = await _controller.runJavaScriptReturningResult(_openLoginJs);
      if (!'$r'.contains('clicked')) {
        // The page may still be rendering; retry shortly.
        Future.delayed(const Duration(milliseconds: 900), _openOfficialForm);
      }
    } catch (_) {
      if (mounted) setState(() => _opening = false);
    }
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
    _reveal?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final secure = _host.endsWith('premierleague.com');
    return ProtectedFlow(
      child: Scaffold(
        appBar: AppBar(
          title: Text(_mode == LoginMode.signIn ? 'Sign in' : 'Create account'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(82),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.l, 0, Gap.l, Gap.s),
                child: SegmentedButton<LoginMode>(
                  key: const Key('login_mode'),
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: LoginMode.signIn, label: Text('Sign in'), icon: Icon(Icons.login_rounded)),
                    ButtonSegment(
                        value: LoginMode.signUp, label: Text('Create account'), icon: Icon(Icons.person_add_rounded)),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (v) => setState(() => _mode = v.first),
                ),
              ),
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
          if (_opening && !_completing)
            Container(
              key: const Key('login_opening'),
              color: Theme.of(context).colorScheme.surface,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(Gap.xl),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const CircularProgressIndicator(),
                const SizedBox(height: Gap.l),
                Text(
                    _mode == LoginMode.signIn
                        ? 'Opening secure Premier League sign-in…'
                        : 'Opening secure Premier League registration…',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
            ),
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
                  (_mode == LoginMode.signIn
                      ? 'Enter your Premier League email and password in the secure form above (${_host.isEmpty ? 'premierleague.com' : _host}). The app never sees your password — only an encrypted session token is kept on this device.'
                      : 'New to FPL? On the form above choose "Register" / "Create account", then pick your team on the next screens. You come back here signed in automatically.'),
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
