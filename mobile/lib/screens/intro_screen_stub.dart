import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/sure_spacing.dart';
import '../widgets/sure_card.dart';

class IntroScreenPlatform extends StatelessWidget {
  const IntroScreenPlatform({super.key, this.onStartChat});

  final VoidCallback? onStartChat;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(SureSpacing.xl) +
          EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SureCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.introTitle,
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: SureSpacing.md),
                Text(l.introPending),
                if (onStartChat != null)
                  TextButton(
                      onPressed: onStartChat, child: Text(l.introAssistant)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
