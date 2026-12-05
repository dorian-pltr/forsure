import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';

class SureSpinner extends StatelessWidget {
  const SureSpinner({super.key, this.color, this.size = 20});
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final apple = theme.platform == TargetPlatform.iOS ||
        theme.platform == TargetPlatform.macOS;
    final label = Localizations.of<AppLocalizations>(context, AppLocalizations)
            ?.loadingState ??
        MaterialLocalizations.of(context).refreshIndicatorSemanticLabel;
    return Semantics(
        label: label,
        child: ExcludeSemantics(
            child: SizedBox.square(
                dimension: size,
                child: apple
                    ? CupertinoActivityIndicator(
                        color: color,
                        radius: size / 2,
                        animating: !MediaQuery.disableAnimationsOf(context))
                    : CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: color == null
                            ? null
                            : AlwaysStoppedAnimation(color),
                        value: MediaQuery.disableAnimationsOf(context)
                            ? 0.75
                            : null))));
  }
}
