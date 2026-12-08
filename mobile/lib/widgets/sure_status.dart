import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import 'sure_button.dart';
import 'sure_spinner.dart';
export 'sure_spinner.dart';

/// Page and list feedback share typography, spacing and the same retry action.
class SureStatus extends StatelessWidget {
  const SureStatus(
      {super.key,
      this.title,
      this.detail,
      this.icon = Icons.error_outline,
      this.onRetry,
      this.actionLabel})
      : _loadFailed = false;

  const SureStatus.loadError({super.key, required this.onRetry, this.detail})
      : _loadFailed = true,
        title = null,
        icon = Icons.error_outline,
        actionLabel = null;

  final String? title, detail, actionLabel;
  final IconData icon;
  final VoidCallback? onRetry;
  final bool _loadFailed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final palette = SureColors.of(context).palette;
    final heading =
        _loadFailed ? AppLocalizations.of(context).loadingFailed : title;
    return Center(
        child: SingleChildScrollView(
            primary: false,
            child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: SureSpacing.xl, vertical: SureSpacing.xxl),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icon, size: 32, color: palette.textSecondary),
                  if (heading != null) ...[
                    const SizedBox(height: SureSpacing.md),
                    Text(heading,
                        textAlign: TextAlign.center, style: theme.titleMedium)
                  ],
                  if (detail != null && detail!.isNotEmpty) ...[
                    const SizedBox(height: SureSpacing.sm),
                    Text(detail!,
                        textAlign: TextAlign.center,
                        style: theme.bodyMedium
                            ?.copyWith(color: palette.textSecondary))
                  ],
                  if (onRetry != null) ...[
                    const SizedBox(height: SureSpacing.lg),
                    SureButton(
                        label: actionLabel ??
                            AppLocalizations.of(context).commonTryAgain,
                        onPressed: onRetry,
                        size: SureButtonSize.lg,
                        variant: SureButtonVariant.outline)
                  ]
                ]))));
  }
}

class SureLoading extends StatelessWidget {
  const SureLoading({super.key});

  @override
  Widget build(BuildContext context) => const Center(
          child: Padding(
        padding: EdgeInsets.all(SureSpacing.xl),
        child: SizedBox.square(dimension: 24, child: SureSpinner()),
      ));
}

/// Feedback stays next to the form so entries survive a recoverable error.
class SureNotice extends StatelessWidget {
  const SureNotice(
      {super.key,
      required this.message,
      required this.onDismiss,
      this.success = false});
  final String message;
  final VoidCallback onDismiss;
  final bool success;
  @override
  Widget build(BuildContext context) {
    final p = SureColors.of(context).palette;
    return Semantics(
        liveRegion: true,
        child: Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
            decoration: BoxDecoration(
                color: success
                    ? p.success.withValues(alpha: .12)
                    : p.destructiveSubtle,
                borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              Icon(success ? Icons.check_circle_outline : Icons.error_outline,
                  color: success ? p.success : p.destructive),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(message,
                      style: Theme.of(context).textTheme.bodyMedium)),
              IconButton(
                  onPressed: onDismiss,
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  icon: const Icon(Icons.close, size: 20))
            ])));
  }
}
