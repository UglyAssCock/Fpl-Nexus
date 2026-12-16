import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

import '../../core/network/api_exception.dart';
import '../theme/app_theme.dart';

/// Shimmering placeholder block.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, this.height = 16, this.radius = 8});
  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: c.skeletonBase,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class Shimmering extends StatelessWidget {
  const Shimmering({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Shimmer.fromColors(
      baseColor: c.skeletonBase,
      highlightColor: c.skeletonHighlight,
      period: const Duration(milliseconds: 1300),
      child: child,
    );
  }
}

/// Generic list skeleton.
class ListSkeleton extends StatelessWidget {
  const ListSkeleton({super.key, this.rows = 8, this.header = true});
  final int rows;
  final bool header;

  @override
  Widget build(BuildContext context) {
    return Shimmering(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(Gap.page),
        children: [
          if (header) ...[
            const SkeletonBox(height: 120, radius: Gap.radius),
            const SizedBox(height: Gap.l),
          ],
          for (var i = 0; i < rows; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.m),
              child: Row(children: [
                const SkeletonBox(width: 40, height: 40, radius: 20),
                const SizedBox(width: Gap.m),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SkeletonBox(width: 120 + (i % 3) * 30.0, height: 13),
                    const SizedBox(height: 6),
                    const SkeletonBox(width: 80, height: 11),
                  ]),
                ),
                const SkeletonBox(width: 36, height: 20),
              ]),
            ),
        ],
      ),
    );
  }
}

/// Dashboard-style skeleton with tiles.
class DashboardSkeleton extends StatelessWidget {
  const DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmering(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(Gap.page),
        children: [
          Row(children: const [
            SkeletonBox(width: 52, height: 52, radius: 26),
            SizedBox(width: Gap.m),
            Expanded(child: SkeletonBox(height: 40)),
          ]),
          const SizedBox(height: Gap.l),
          const SkeletonBox(height: 150, radius: Gap.radius),
          const SizedBox(height: Gap.m),
          Row(children: const [
            Expanded(child: SkeletonBox(height: 80, radius: Gap.radius)),
            SizedBox(width: Gap.m),
            Expanded(child: SkeletonBox(height: 80, radius: Gap.radius)),
          ]),
          const SizedBox(height: Gap.m),
          const SkeletonBox(height: 200, radius: Gap.radius),
          const SizedBox(height: Gap.m),
          const SkeletonBox(height: 120, radius: Gap.radius),
        ],
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final c = AppColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Gap.xxl),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 36, color: scheme.primary),
          ),
          const SizedBox(height: Gap.l),
          Text(title, style: t.titleMedium, textAlign: TextAlign.center),
          if (message != null) ...[
            const SizedBox(height: Gap.s),
            Text(message!,
                textAlign: TextAlign.center,
                style: t.bodyMedium?.copyWith(color: c.muted)),
          ],
          if (action != null) ...[
            const SizedBox(height: Gap.l),
            FilledButton(onPressed: onAction, child: Text(action!)),
          ],
        ]),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, this.onRetry, this.compact = false});
  final Object error;
  final VoidCallback? onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final e = ApiException.from(error);
    final icon = switch (e.kind) {
      ApiErrorKind.offline => Icons.wifi_off_rounded,
      ApiErrorKind.timeout => Icons.hourglass_bottom_rounded,
      ApiErrorKind.unauthorized || ApiErrorKind.forbidden => Icons.lock_outline_rounded,
      ApiErrorKind.gameUpdating => Icons.update_rounded,
      ApiErrorKind.notFound => Icons.search_off_rounded,
      _ => Icons.error_outline_rounded,
    };
    if (compact) {
      final c = AppColors.of(context);
      return Padding(
        padding: const EdgeInsets.all(Gap.m),
        child: Row(children: [
          Icon(icon, color: c.danger, size: 20),
          const SizedBox(width: Gap.s),
          Expanded(child: Text(e.message, style: const TextStyle(fontSize: 13))),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Retry')),
        ]),
      );
    }
    return EmptyView(
      icon: icon,
      title: e.title,
      message: e.message,
      action: onRetry == null ? null : 'Try again',
      onAction: onRetry,
    );
  }
}

/// Renders an [AsyncValue] with the app's standard loading / error states.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.data,
    this.loading,
    this.onRetry,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final Widget? loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return value.when(
      skipLoadingOnRefresh: true,
      skipLoadingOnReload: true,
      data: data,
      loading: () => loading ?? const ListSkeleton(),
      error: (e, _) => ErrorView(error: e, onRetry: onRetry),
    );
  }
}
