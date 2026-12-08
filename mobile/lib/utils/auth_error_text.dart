import '../l10n/app_localizations.dart';

/// Maps known client errors to the current app language. The server may send
/// arbitrary prose or proxy diagnostics, so unknown messages use a local fallback.
String authErrorText(AppLocalizations l, String? error, String fallback) =>
    switch (error) {
      'Invalid authentication code. Please try again.' => l.loginCodeInvalid,
      'Invalid API key' => l.loginApiKeyInvalid,
      'Network unavailable' ||
      'Unable to connect. Please check your network and try again.' =>
        l.loginNetworkFailed,
      'Request timed out' => l.backendConfigTimeout,
      'Invalid response from server' => l.loginServerResponseInvalid,
      _ => fallback,
    };
