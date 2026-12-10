import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/forsure_state_sync.dart';

void showForSureSaveFailure(BuildContext context, ForSureSaveResult result) {
  final l = AppLocalizations.of(context);
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(result == ForSureSaveResult.conflict
        ? l.forSureSaveConflict
        : l.forSureSaveUnavailable),
  ));
}
