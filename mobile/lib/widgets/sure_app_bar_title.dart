import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../theme/sure_colors.dart';
import 'sure_spinner.dart';

/// Standard AppBar title with operational status only when it needs attention.
///
/// Fresh cache timestamps stay out of the title. Loading, stale data and refresh
/// failures remain visible; domain dates belong in the content itself.
class SureAppBarTitle extends StatelessWidget {
  const SureAppBarTitle({
    super.key,
    required this.title,
    this.updatedAt,
    this.isRefreshing = false,
    this.showRefreshSpinner = true,
    this.refreshingLabel,
    this.isStale = false,
    this.refreshFailed = false,
    this.onRetry,
    this.contextLabel,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  final String title;
  final DateTime? updatedAt;
  final bool isRefreshing;
  final bool showRefreshSpinner;
  final String? refreshingLabel;
  final bool isStale;
  final bool refreshFailed;
  final VoidCallback? onRetry;
  final String? contextLabel;
  final CrossAxisAlignment crossAxisAlignment;

  static String? formatFreshness(
    BuildContext context, {
    required DateTime? updatedAt,
    required bool isRefreshing,
    String? refreshingLabel,
    DateTime? now,
  }) {
    final l = AppLocalizations.of(context);
    if (isRefreshing) return refreshingLabel ?? l.dataRefreshing;
    if (updatedAt == null || updatedAt.millisecondsSinceEpoch <= 0) return null;

    final current = (now ?? DateTime.now()).toLocal();
    final displayDate = updatedAt.toLocal();
    final diff = current.difference(displayDate);
    if (diff.inSeconds < 60) return l.dataFetchedNow;
    if (diff.inMinutes < 60) return l.dataFetchedMinutes(diff.inMinutes);
    final time = DateFormat.Hm(l.localeName).format(displayDate);
    final sameDay = current.year == displayDate.year &&
        current.month == displayDate.month &&
        current.day == displayDate.day;
    if (sameDay) return l.dataFetchedAt(time);
    final date = DateFormat.MMMd(l.localeName).format(displayDate);
    return l.dataFetchedAt('$date · $time');
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final hasError = refreshFailed && !isRefreshing;
    final status = hasError
        ? l.refreshFailed
        : (isRefreshing || isStale)
            ? formatFreshness(
                context,
                updatedAt: updatedAt,
                isRefreshing: isRefreshing,
                refreshingLabel: refreshingLabel,
              )
            : null;
    final subtitle = [
      if (contextLabel != null) contextLabel,
      if (status != null) status
    ].join(' · ');
    if (subtitle.isEmpty) {
      return Text(title);
    }
    final palette = SureColors.of(context).palette;
    final showDot = hasError || (isStale && !isRefreshing);
    final subtitleColor = showDot ? palette.warning : palette.textSubdued;
    final subtitleStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: subtitleColor,
          fontWeight: hasError ? FontWeight.w500 : FontWeight.w400,
          height: 1.15,
        );
    final subtitleRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isRefreshing && showRefreshSpinner) ...[
          ExcludeSemantics(
              child: SureSpinner(size: 11, color: palette.textSubdued)),
          const SizedBox(width: 6),
        ] else if (showDot) ...[
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: palette.warning,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: subtitleStyle,
          ),
        ),
        if (hasError && onRetry != null) ...[
          const SizedBox(width: 4),
          Icon(
            Icons.refresh,
            size: 11,
            color: subtitleColor,
          ),
        ],
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: crossAxisAlignment,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (hasError && onRetry != null)
          Tooltip(
            message: l.commonTryAgain,
            child: InkWell(
              onTap: onRetry,
              borderRadius: BorderRadius.circular(4),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: subtitleRow,
              ),
            ),
          )
        else
          subtitleRow,
      ],
    );
  }
}
