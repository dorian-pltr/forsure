import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../theme/sure_colors.dart';

/// Standard AppBar title with a subtle data-freshness subtitle underneath.
///
/// Renders only [title] when neither [isRefreshing] nor [updatedAt] is active,
/// keeping layout and existing widget tests clean before the first load.
class SureAppBarTitle extends StatelessWidget {
  const SureAppBarTitle({
    super.key,
    required this.title,
    this.updatedAt,
    this.isRefreshing = false,
    this.refreshingLabel,
    this.isStale = false,
    this.errorText,
    this.onRetry,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  final String title;
  final DateTime? updatedAt;
  final bool isRefreshing;
  final String? refreshingLabel;
  final bool isStale;
  final String? errorText;
  final VoidCallback? onRetry;
  final CrossAxisAlignment crossAxisAlignment;

  static String? formatFreshness(
    BuildContext context, {
    required DateTime? updatedAt,
    required bool isRefreshing,
    String? refreshingLabel,
    DateTime? now,
  }) {
    final locale = AppLocalizations.of(context).localeName;
    final isFr = locale.startsWith('fr');
    if (isRefreshing) {
      return refreshingLabel ?? (isFr ? 'Actualisation…' : 'Updating…');
    }
    if (updatedAt == null) return null;

    final current = now ?? DateTime.now();
    final diff = current.difference(updatedAt);
    if (diff.inSeconds < 60) {
      return isFr ? 'Mis à jour à l’instant' : 'Updated just now';
    }
    if (diff.inMinutes < 60) {
      final mins = diff.inMinutes;
      return isFr ? 'Mis à jour il y a $mins min' : 'Updated ${mins}m ago';
    }
    final time = DateFormat.Hm(locale).format(updatedAt);
    final sameDay = current.year == updatedAt.year &&
        current.month == updatedAt.month &&
        current.day == updatedAt.day;
    if (sameDay) {
      return isFr ? 'Mis à jour à $time' : 'Updated at $time';
    }
    final date = DateFormat.MMMd(locale).format(updatedAt);
    return isFr ? 'Mis à jour le $date · $time' : 'Updated $date · $time';
  }

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null && errorText!.isNotEmpty && !isRefreshing;
    final subtitle = hasError
        ? errorText
        : formatFreshness(
            context,
            updatedAt: updatedAt,
            isRefreshing: isRefreshing,
            refreshingLabel: refreshingLabel,
          );
    if (subtitle == null) {
      return Text(title);
    }
    final palette = SureColors.of(context).palette;
    final showDot = hasError || (isStale && !isRefreshing);
    final subtitleColor =
        showDot ? palette.warning : palette.textSubdued;
    final subtitleStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: subtitleColor,
          fontWeight: hasError ? FontWeight.w500 : FontWeight.w400,
          height: 1.15,
        );
    final subtitleRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isRefreshing) ...[
          CupertinoActivityIndicator(
            radius: 5.5,
            color: palette.textSubdued,
          ),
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
          InkWell(
            onTap: onRetry,
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 1),
              child: subtitleRow,
            ),
          )
        else
          subtitleRow,
      ],
    );
  }
}
