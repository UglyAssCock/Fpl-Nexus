import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ads/ad_providers.dart';
import '../../ads/ad_widgets.dart';
import '../../core/config/app_config.dart';
import '../../state/settings.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/brand.dart';

class _Page {
  const _Page(this.title, this.body, this.art);
  final String title;
  final String body;
  final Widget art;
}

/// First-launch tutorial. Shown once; can be restarted from Settings.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  static final _pages = <_Page>[
    const _Page('Welcome to ${AppConfig.appName}',
        'A fast, modern companion for your fantasy football season — built around real, official game data.',
        _ArtWelcome()),
    const _Page('Your dashboard',
        'Rank, points, team value, deadline countdown and your season trend — all on one screen.',
        _ArtDashboard()),
    const _Page('Manage your team',
        'See your squad on a live pitch, plan transfers with budget and rule checks, and set up chips.',
        _ArtPitch()),
    const _Page('Analyse players & fixtures',
        'Search every player, compare stats side by side, and spot easy runs with the difficulty matrix.',
        _ArtAnalyse()),
    const _Page('Track the live gameweek',
        'Follow provisional points, bonus and captain returns as the matches unfold.',
        _ArtLive()),
    const _Page('Connect your account',
        'Link your public Manager ID in seconds, or sign in on the official Premier League page to manage your team. We never see your password.',
        _ArtConnect()),
  ];

  bool get _last => _index == _pages.length - 1;

  Future<void> _finish({bool connect = false}) async {
    await ref.read(settingsProvider.notifier).completeOnboarding();
    final ads = ref.read(adManagerProvider);
    ads.appReady = true;
    ads.initialise();
    if (!mounted) return;
    context.go('/home');
    if (connect) context.push('/connect');
  }

  void _go(int i) => _controller.animateToPage(i,
      duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = AppColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ProtectedFlow(
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.l, Gap.s, Gap.s, 0),
              child: Row(children: [
                const BrandMark(size: 28),
                const SizedBox(width: Gap.s),
                Expanded(
                  child: Text(AppConfig.appName,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleMedium),
                ),
                AnimatedOpacity(
                  opacity: _last ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: TextButton(
                    key: const Key('onboarding_skip'),
                    onPressed: _last ? null : () => _finish(),
                    child: const Text('Skip'),
                  ),
                ),
              ]),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) {
                  final p = _pages[i];
                  return AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      final page = _controller.hasClients && _controller.position.haveDimensions
                          ? (_controller.page ?? 0)
                          : 0.0;
                      final delta = (page - i).clamp(-1.0, 1.0);
                      return Opacity(
                        opacity: (1 - delta.abs() * 0.6).clamp(0.0, 1.0),
                        child: Transform.translate(
                            offset: Offset(delta * -40, 0), child: child),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
                      child: Column(children: [
                        const Spacer(),
                        SizedBox(height: 260, child: Center(child: p.art)),
                        const Spacer(),
                        Text(p.title,
                            textAlign: TextAlign.center,
                            style: t.headlineSmall),
                        const SizedBox(height: Gap.m),
                        Text(p.body,
                            textAlign: TextAlign.center,
                            style: t.bodyLarge?.copyWith(color: c.muted, height: 1.45)),
                        const Spacer(),
                      ]),
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _pages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _index ? 22 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: i == _index ? scheme.primary : c.cardBorder,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(Gap.xl),
              child: _last
                  ? Column(children: [
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          key: const Key('onboarding_connect'),
                          onPressed: () => _finish(connect: true),
                          child: const Text('Connect my FPL team'),
                        ),
                      ),
                      const SizedBox(height: Gap.s),
                      Row(children: [
                        TextButton(
                            onPressed: () => _go(_index - 1),
                            child: const Text('Back')),
                        const Spacer(),
                        TextButton(
                          key: const Key('onboarding_get_started'),
                          onPressed: () => _finish(),
                          child: const Text('Get started'),
                        ),
                      ]),
                    ])
                  : Row(children: [
                      AnimatedOpacity(
                        opacity: _index == 0 ? 0 : 1,
                        duration: const Duration(milliseconds: 200),
                        child: TextButton(
                          onPressed: _index == 0 ? null : () => _go(_index - 1),
                          child: const Text('Back'),
                        ),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        key: const Key('onboarding_next'),
                        onPressed: () => _go(_index + 1),
                        icon: const Icon(Icons.arrow_forward_rounded),
                        label: const Text('Next'),
                      ),
                    ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ illustrations

class _Halo extends StatelessWidget {
  const _Halo({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).colorScheme.primary;
    return Container(
      width: 250,
      height: 250,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [
          p.withValues(alpha: 0.26),
          p.withValues(alpha: 0.06),
          Colors.transparent,
        ], stops: const [0, 0.6, 1]),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}

class _ArtCard extends StatelessWidget {
  const _ArtCard({required this.child, this.width = 190, this.height = 120});
  final Widget child;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.of(context).cardBorder),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 24,
                offset: const Offset(0, 10)),
          ],
        ),
        child: child,
      );
}

class _ArtWelcome extends StatelessWidget {
  const _ArtWelcome();
  @override
  Widget build(BuildContext context) =>
      const _Halo(child: BrandMark(size: 132));
}

class _ArtDashboard extends StatelessWidget {
  const _ArtDashboard();
  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).colorScheme.primary;
    final c = AppColors.of(context);
    return _Halo(
      child: _ArtCard(
        height: 150,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('Overall rank', style: TextStyle(fontSize: 10, color: c.muted)),
            const Spacer(),
            Icon(Icons.trending_up_rounded, size: 16, color: c.success),
          ]),
          const Text('124,503', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          const Spacer(),
          SizedBox(
            height: 56,
            child: CustomPaint(
              size: const Size(double.infinity, 56),
              painter: _SparkPainter(p),
            ),
          ),
        ]),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size s) {
    const pts = [0.7, 0.55, 0.62, 0.4, 0.45, 0.3, 0.35, 0.15, 0.2];
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final x = s.width * i / (pts.length - 1);
      final y = s.height * pts[i];
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    final fill = Path.from(path)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0)],
          ).createShader(Offset.zero & s));
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ArtPitch extends StatelessWidget {
  const _ArtPitch();
  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final p = Theme.of(context).colorScheme.primary;
    Widget dot([bool cap = false]) => Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: cap ? p : Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.black26),
          ),
        );
    return _Halo(
      child: Container(
        width: 170,
        height: 200,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [c.pitchTop, c.pitchBottom],
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [dot()]),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [dot(), dot(), dot(), dot()]),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [dot(), dot(true), dot(), dot()]),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [dot(), dot()]),
        ]),
      ),
    );
  }
}

class _ArtAnalyse extends StatelessWidget {
  const _ArtAnalyse();
  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final p = Theme.of(context).colorScheme.primary;
    final heights = [0.5, 0.8, 0.35, 0.95, 0.6, 0.7];
    return _Halo(
      child: _ArtCard(
        height: 150,
        child: Column(children: [
          Row(children: [
            for (final d in [2, 3, 5, 2, 4])
              Expanded(
                child: Container(
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                      color: c.fdrColor(d), borderRadius: BorderRadius.circular(4)),
                ),
              ),
          ]),
          const SizedBox(height: 12),
          Expanded(
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < heights.length; i++)
                Expanded(
                  child: FractionallySizedBox(
                    heightFactor: heights[i],
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: i.isEven ? p : p.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _ArtLive extends StatefulWidget {
  const _ArtLive();
  @override
  State<_ArtLive> createState() => _ArtLiveState();
}

class _ArtLiveState extends State<_ArtLive> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return _Halo(
      child: Stack(alignment: Alignment.center, children: [
        AnimatedBuilder(
          animation: _a,
          builder: (context, _) => Container(
            width: 120 + 60 * _a.value,
            height: 120 + 60 * _a.value,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                  color: c.danger.withValues(alpha: (1 - _a.value) * 0.6), width: 3),
            ),
          ),
        ),
        _ArtCard(
          width: 140,
          height: 110,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: c.danger, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Text('LIVE', style: TextStyle(color: c.danger, fontWeight: FontWeight.w900, fontSize: 12)),
            ]),
            const SizedBox(height: 6),
            const Text('67 pts', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          ]),
          ),
        ),
      ]),
    );
  }
}

class _ArtConnect extends StatelessWidget {
  const _ArtConnect();
  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).colorScheme.primary;
    return _Halo(
      child: Stack(alignment: Alignment.center, children: [
        Transform.rotate(
          angle: -math.pi / 14,
          child: _ArtCard(
            width: 150,
            height: 96,
            child: Row(children: [
              Icon(Icons.badge_rounded, color: p, size: 34),
              const SizedBox(width: 10),
              const Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Manager ID', style: TextStyle(fontSize: 10)),
                    Text('••••••', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  ]),
                ),
              ),
            ]),
          ),
        ),
        Positioned(
          right: 36,
          bottom: 40,
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: p, shape: BoxShape.circle),
            child: Icon(Icons.lock_rounded, color: AppTheme.onColor(p)),
          ),
        ),
      ]),
    );
  }
}
