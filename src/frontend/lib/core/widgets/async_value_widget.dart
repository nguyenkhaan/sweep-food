import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/core/error/error_mapper.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/core/widgets/error_view.dart';
import 'package:sweepfood/core/widgets/loading_skeleton.dart';

/// Renders an [AsyncValue]: [data] on success, a skeleton while loading, an
/// [ErrorView] (with retry) on error. Keeps screens free of `.when(...)` noise.
class AsyncValueWidget<T> extends StatelessWidget {
  const AsyncValueWidget({
    required this.value,
    required this.data,
    this.loading,
    this.onRetry,
    this.errorBuilder,
    this.skeletonCount = 5,
    this.delaySkeleton = true,
    super.key,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final Widget? loading;
  final VoidCallback? onRetry;
  final Widget Function(Failure failure)? errorBuilder;
  final int skeletonCount;

  /// Suppresses fast (<180ms) skeleton flashes by default (`ui-states-and-feedback`).
  final bool delaySkeleton;

  @override
  Widget build(BuildContext context) {
    return value.when(
      skipLoadingOnReload: true,
      skipLoadingOnRefresh: true,
      data: data,
      loading: () {
        final raw = loading ?? SkeletonList(count: skeletonCount);
        if (!delaySkeleton || raw is DelayedSkeleton) return raw;
        return DelayedSkeleton(child: raw);
      },
      error: (err, st) {
        final failure = err is Failure ? err : mapError(err, st);
        if (errorBuilder != null) return errorBuilder!(failure);
        return ErrorView.fromFailure(failure, onRetry: onRetry);
      },
    );
  }
}
