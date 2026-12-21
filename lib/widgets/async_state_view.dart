import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kafu/core/errors/app_failure.dart';
import 'package:kafu/core/l10n/l10n.dart';
import 'package:kafu/theme/kafu_colors.dart';
import 'package:kafu/theme/kafu_spacing.dart';
import 'package:kafu/widgets/kafu_button.dart';
import 'package:kafu/widgets/kafu_card.dart';
import 'package:material_ui/material_ui.dart';

/// Standard 4 states required for every KAFU data view (`GEMINI.md`).
enum AsyncViewStatus { loading, empty, error, success }

/// Standardized container rendering loading, empty, error (with retry), and
/// success states consistently across KAFU.
class AsyncStateView extends StatelessWidget {
  const AsyncStateView({
    super.key,
    required this.status,
    required this.builder,
    this.loadingMessage,
    this.emptyIcon = Icons.inbox_outlined,
    this.emptyTitle,
    this.emptySubtitle,
    this.emptyActionLabel,
    this.onEmptyAction,
    this.errorTitle,
    this.errorMessage,
    this.onRetry,
  });

  /// Builds an [AsyncStateView] directly from a Riverpod [AsyncValue].
  static Widget fromAsyncValue<T>({
    Key? key,
    required AsyncValue<T> value,
    required Widget Function(BuildContext context, T data) dataBuilder,
    bool Function(T data)? isEmpty,
    String? loadingMessage,
    IconData emptyIcon = Icons.inbox_outlined,
    String? emptyTitle,
    String? emptySubtitle,
    String? emptyActionLabel,
    VoidCallback? onEmptyAction,
    String? errorTitle,
    VoidCallback? onRetry,
  }) {
    return Builder(
      builder: (context) {
        final l10n = context.l10n;
        return value.when(
          loading: () => AsyncStateView(
            key: key,
            status: AsyncViewStatus.loading,
            loadingMessage: loadingMessage,
            builder: (_) => const SizedBox.shrink(),
          ),
          error: (error, _) {
            final message = error is AppFailure
                ? error.localizedMessage(l10n)
                : l10n.commonErrorGeneric;
            return AsyncStateView(
              key: key,
              status: AsyncViewStatus.error,
              errorTitle: errorTitle,
              errorMessage: message,
              onRetry: onRetry,
              builder: (_) => const SizedBox.shrink(),
            );
          },
          data: (data) {
            final empty = isEmpty?.call(data) ?? false;
            return AsyncStateView(
              key: key,
              status: empty ? AsyncViewStatus.empty : AsyncViewStatus.success,
              emptyIcon: emptyIcon,
              emptyTitle: emptyTitle,
              emptySubtitle: emptySubtitle,
              emptyActionLabel: emptyActionLabel,
              onEmptyAction: onEmptyAction,
              builder: (ctx) => dataBuilder(ctx, data),
            );
          },
        );
      },
    );
  }

  final AsyncViewStatus status;
  final WidgetBuilder builder;
  final String? loadingMessage;
  final IconData emptyIcon;
  final String? emptyTitle;
  final String? emptySubtitle;
  final String? emptyActionLabel;
  final VoidCallback? onEmptyAction;
  final String? errorTitle;
  final String? errorMessage;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final child = switch (status) {
      AsyncViewStatus.loading => _LoadingState(message: loadingMessage),
      AsyncViewStatus.empty => _EmptyState(
        icon: emptyIcon,
        title: emptyTitle,
        subtitle: emptySubtitle,
        actionLabel: emptyActionLabel,
        onAction: onEmptyAction,
      ),
      AsyncViewStatus.error => _ErrorState(
        title: errorTitle,
        message: errorMessage,
        onRetry: onRetry,
      ),
      AsyncViewStatus.success => builder(context),
    };

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: child,
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;

    return Center(
      key: const ValueKey<String>('async-loading'),
      child: Padding(
        padding: KafuSpacing.pagePadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const CircularProgressIndicator(),
            const SizedBox(height: KafuSpacing.md),
            Text(
              message ?? l10n.commonLoading,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String? title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;

    return Center(
      key: const ValueKey<String>('async-empty'),
      child: SingleChildScrollView(
        padding: KafuSpacing.pagePadding,
        child: KafuCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 40, color: colors.textSecondary),
              const SizedBox(height: KafuSpacing.md),
              Text(
                title ?? l10n.commonEmptyTitle,
                style: textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: KafuSpacing.sm),
              Text(
                subtitle ?? l10n.commonEmptySubtitle,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              if (actionLabel != null && onAction != null) ...<Widget>[
                const SizedBox(height: KafuSpacing.lg),
                KafuButton(label: actionLabel!, onPressed: onAction),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({this.title, this.message, this.onRetry});

  final String? title;
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.kafuColors;
    final textTheme = Theme.of(context).textTheme;
    final l10n = context.l10n;

    return Center(
      key: const ValueKey<String>('async-error'),
      child: SingleChildScrollView(
        padding: KafuSpacing.pagePadding,
        child: KafuCard(
          borderColor: colors.error.withValues(alpha: 0.4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.error_outline_rounded, size: 40, color: colors.error),
              const SizedBox(height: KafuSpacing.md),
              Text(
                title ?? l10n.commonErrorTitle,
                style: textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: KafuSpacing.sm),
              Text(
                message ?? l10n.commonErrorGeneric,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              if (onRetry != null) ...<Widget>[
                const SizedBox(height: KafuSpacing.lg),
                KafuButton(
                  label: l10n.commonRetry,
                  onPressed: onRetry,
                  icon: Icons.refresh_rounded,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
