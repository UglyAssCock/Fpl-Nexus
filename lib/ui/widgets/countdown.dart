import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';

/// Ticks once per second (or per minute when the deadline is far away) so a
/// countdown never rebuilds more than necessary.
class Countdown extends StatefulWidget {
  const Countdown({super.key, required this.target, required this.builder});
  final DateTime target;
  final Widget Function(BuildContext context, Duration remaining, String text) builder;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(covariant Countdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.target != widget.target) _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    final remaining = widget.target.difference(DateTime.now());
    if (remaining.isNegative) return;
    final tick = remaining > const Duration(days: 1)
        ? const Duration(minutes: 1)
        : const Duration(seconds: 1);
    _timer = Timer.periodic(tick, (_) {
      if (!mounted) return;
      setState(() {});
      if (widget.target.isBefore(DateTime.now())) _timer?.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.target.difference(DateTime.now());
    return widget.builder(context, r, Fmt.countdown(r));
  }
}
