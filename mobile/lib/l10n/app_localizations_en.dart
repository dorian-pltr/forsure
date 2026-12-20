// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'ForSure';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String get commonTryAgain => 'Try Again';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonAll => 'All';

  @override
  String get commonRefresh => 'Refresh';

  @override
  String get commonClose => 'Close';

  @override
  String get commonUndo => 'Undo';

  @override
  String get chatSuggestionNetWorth => 'What is my current net worth?';

  @override
  String get chatSuggestionSpending =>
      'How has my spending changed this month?';

  @override
  String get chatSuggestionSavings => 'How can I improve my savings rate?';

  @override
  String get chatSuggestionExpenses => 'What are my biggest expenses lately?';

  @override
  String get performanceCachedData => 'Cached data';

  @override
  String get loginFailed =>
      'Unable to sign in. Check your credentials and try again.';

  @override
  String get loginCodeInvalid => 'Incorrect authentication code. Try again.';

  @override
  String get loginNetworkFailed =>
      'Cannot reach the server. Check your connection and server address.';

  @override
  String get loginServerResponseInvalid =>
      'The server returned an unexpected response. Check its address.';

  @override
  String get loginSsoFailed =>
      'Sign-in with the identity provider failed. Try again.';

  @override
  String get backendConfigSaveUnavailable =>
      'Unable to save the address. Try again.';

  @override
  String get loginEmailLabel => 'Email';

  @override
  String get loginEmailRequired => 'Email is required';

  @override
  String get loginEmailInvalid => 'Please enter a valid email';

  @override
  String get loginPasswordLabel => 'Password';

  @override
  String get loginPasswordRequired => 'Password is required';

  @override
  String get loginSignIn => 'Sign in';

  @override
  String get loginSignInWithGoogle => 'Sign in with Google';

  @override
  String get loginMfaLabel => 'Authentication Code';

  @override
  String get loginApiKeyLabel => 'API Key';

  @override
  String get navHome => 'Home';

  @override
  String get quoteDate => 'Quote date';

  @override
  String get navInvest => 'Invest';

  @override
  String get bySecurity => 'By security';

  @override
  String get byWallet => 'By wallet';

  @override
  String get oneMonth => '1 month';

  @override
  String get threeMonths => '3 months';

  @override
  String get oneYear => '1 year';

  @override
  String get allTime => 'All history';

  @override
  String get customDates => 'Custom dates';

  @override
  String get periodGain => 'Period gain';

  @override
  String get netContributions => 'Net contributions';

  @override
  String get sortValue => 'Sort by value';

  @override
  String get sortReturn => 'Sort by return';

  @override
  String get sortWeight => 'Sort by weight';

  @override
  String get positionValue => 'Position value';

  @override
  String get costBasis => 'Cost of units held';

  @override
  String get unrealized => 'Unrealized gain';

  @override
  String get lastPrice => 'Last price';

  @override
  String get periodTrades => 'Recent trades';

  @override
  String get brokerCash => 'Account cash';

  @override
  String get cryptoOnly => 'Crypto only';

  @override
  String get returnCurve => 'Return curve (TWR)';

  @override
  String get coverageIncomplete => 'Incomplete history or unreconciled flows';

  @override
  String get personalReturn => 'Annualized personal return (IRR)';

  @override
  String get annualReturns => 'Calendar years';

  @override
  String get providerSync => 'Bank connections';

  @override
  String get lastSync => 'Last successful sync';

  @override
  String get lastSyncUnknown => 'Last successful sync unknown';

  @override
  String get toReview => 'To review';

  @override
  String get planned => 'Scheduled';

  @override
  String get matched => 'Matched';

  @override
  String get recordedPaid => 'Recorded as paid';

  @override
  String get skippedBill => 'Skipped';

  @override
  String get billsDue => 'Recurring bills';

  @override
  String get noConnections => 'No provider connections reported';

  @override
  String get noBills => 'No bill due for this month in Sure';

  @override
  String get noLinkedPayment => 'No linked bank entry available';

  @override
  String get savingsReserve => 'Savings accounts';

  @override
  String get liquidAccounts => 'Cash accounts';

  @override
  String get internalTransfer => 'Internal transfer';

  @override
  String get investmentsTitle => 'Investments';

  @override
  String get investmentsMenuSubtitle => 'Positions, allocation and returns';

  @override
  String get investmentsPositions => 'Positions';

  @override
  String get investmentsAllocation => 'Allocation';

  @override
  String get investmentsPerformance => 'Returns';

  @override
  String get investmentsNoAccounts => 'No investment or crypto accounts';

  @override
  String get investmentsNoPositions => 'No positions in the latest snapshot';

  @override
  String get investmentsUnavailable => 'Investment data is unavailable.';

  @override
  String get investmentsSignIn => 'Sign in again to load investments.';

  @override
  String investmentsSnapshot(String date) {
    return 'Positions as of $date';
  }

  @override
  String investmentsQuantity(String quantity) {
    return 'Qty $quantity';
  }

  @override
  String investmentsCost(String cost) {
    return 'Avg. cost $cost';
  }

  @override
  String get forSureSaveConflict =>
      'These settings changed on Sure. Review the refreshed values and try again.';

  @override
  String get forSureSaveUnavailable =>
      'Save failed. Connect to Sure and try again.';

  @override
  String get investmentsTargets => 'Allocation targets';

  @override
  String get investmentsTargetAllocation => 'Target allocation';

  @override
  String get investmentsAddTicker => 'Add an investment';

  @override
  String get investmentsTickerInvalid =>
      'Enter a unique ticker, up to 32 characters.';

  @override
  String get investmentsWeightInvalid =>
      'Enter a weight from 0 to 100 with up to four decimals.';

  @override
  String get investmentsUseCurrentWeights => 'Use current weights';

  @override
  String investmentsTargetsTotal(String weight) {
    return 'Assigned $weight of 100%';
  }

  @override
  String investmentsTargetsRemaining(String weight) {
    return '$weight left to assign';
  }

  @override
  String investmentsTargetsOver(String weight) {
    return 'Reduce the total by $weight';
  }

  @override
  String get investmentsClearTargets => 'Clear targets';

  @override
  String get investmentsInvalidTargets =>
      'Use up to 100 unique tickers with weights totaling 100%.';

  @override
  String get investmentsTargetSaveError =>
      'Could not save your targets on this device.';

  @override
  String get investmentsTargetsUnavailable =>
      'Targets require a complete set of positions in one currency.';

  @override
  String get investmentsWeightBasis => 'Excludes cash';

  @override
  String investmentsCashExcluded(String amount) {
    return 'Cash excluded · $amount';
  }

  @override
  String investmentsTargetComparison(String target, String gap) {
    return 'Target $target · Gap $gap';
  }

  @override
  String get investmentsThisMonth => 'This month';

  @override
  String get investmentsYearToDate => 'Year to date';

  @override
  String get investmentsMarketChange =>
      'Market change excluding deposits and withdrawals';

  @override
  String get navTransactions => 'Transactions';

  @override
  String get navSettings => 'Settings';

  @override
  String get navShowAmounts => 'Show amounts';

  @override
  String get navIntro => 'Intro';

  @override
  String get navAssistant => 'Assistant';

  @override
  String get navMore => 'More';

  @override
  String get dashboardSyncError => 'Sync failed';

  @override
  String get dashboardSyncFailed => 'Sync failed. Please try again.';

  @override
  String get dashboardRefreshing => 'Refreshing accounts…';

  @override
  String get dashboardAccountsUpdated => 'Accounts updated';

  @override
  String get dashboardSyncing => 'Syncing data from server…';

  @override
  String get dashboardSynced => 'Synced';

  @override
  String get dashboardErrorLoadingAccounts => 'Failed to load accounts';

  @override
  String get dashboardNoAccounts => 'No accounts yet';

  @override
  String get dashboardNoAccountsSubtitle =>
      'Add accounts in the web app to see them here.';

  @override
  String get dashboardFilterEmpty => 'No accounts match the current filter';

  @override
  String get chatListTitle => 'Chats';

  @override
  String get chatListNewChat => 'New chat';

  @override
  String get chatListEmpty => 'No chats yet';

  @override
  String get chatListEmptySubtitle =>
      'Start a conversation with your AI assistant';

  @override
  String get chatListDeleteTitle => 'Delete Chat';

  @override
  String get chatConversationNewTitle => 'New Conversation';

  @override
  String get chatConversationMessageHint => 'Ask anything about your finances…';

  @override
  String chatConversationGreetingWithName(String firstName) {
    return 'Hi $firstName, how can I help?';
  }

  @override
  String get chatConversationGreetingNoName => 'Hi there, how can I help?';

  @override
  String get transactionFormNewTitle => 'New Transaction';

  @override
  String get transactionFormTypeLabel => 'Type';

  @override
  String get transactionFormTypeExpense => 'Expense';

  @override
  String get transactionFormTypeIncome => 'Income';

  @override
  String get transactionFormAmountLabel => 'Amount';

  @override
  String get transactionFormAmountRequired => 'Amount is required';

  @override
  String get transactionFormAmountInvalid => 'Please enter a valid amount';

  @override
  String get transactionFormDateLabel => 'Date';

  @override
  String get transactionFormNameLabel => 'Name';

  @override
  String get transactionFormCategoryLabel => 'Category';

  @override
  String get transactionEditTitle => 'Edit Transaction';

  @override
  String get transactionEditNameLabel => 'Name';

  @override
  String get transactionEditNameRequired => 'Name is required';

  @override
  String get transactionEditNotesLabel => 'Notes';

  @override
  String get transactionEditCategoryLabel => 'Category';

  @override
  String get transactionEditMerchantLabel => 'Merchant';

  @override
  String get transactionEditTagsLabel => 'Tags';

  @override
  String get transactionEditSaving => 'Saving…';

  @override
  String get transactionsListDeleteTitle => 'Delete Transaction';

  @override
  String transactionsListDeleteSingleContent(String name) {
    return 'Are you sure you want to delete \"$name\"?';
  }

  @override
  String get transactionsListDeleteMultiTitle => 'Delete Transactions';

  @override
  String get transactionsListDeleteMultiContent =>
      'Are you sure you want to delete the selected transactions?';

  @override
  String get transactionsListEmpty => 'No transactions';

  @override
  String get transactionsListAuthFailed =>
      'Authentication failed: Please log in again';

  @override
  String get transactionsListNoTransactionsYet => 'No transactions yet';

  @override
  String get transactionsListEmptyAddFirst =>
      'Tap + to add your first transaction';

  @override
  String get transactionsListNoCategoryMatch =>
      'No transactions match this category';

  @override
  String get transactionsListRetry => 'Retry';

  @override
  String get transactionsListDeletedSuccess => 'Transaction deleted';

  @override
  String get transactionsListSingleDeleteFailed =>
      'Failed to delete transaction';

  @override
  String transactionsListDeletedMulti(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleted $count transactions',
      one: 'Deleted $count transaction',
    );
    return '$_temp0';
  }

  @override
  String get transactionsListDeleteFailed => 'Failed to delete transactions';

  @override
  String get transactionsListDeleteNoToken =>
      'Failed to delete: No access token';

  @override
  String get transactionsListUndoTitle => 'Undo Transaction';

  @override
  String get transactionsListUndoRemovePending =>
      'Remove this pending transaction?';

  @override
  String get transactionsListUndoRestoreConfirm => 'Restore this transaction?';

  @override
  String get transactionsListUndoPendingRemoved =>
      'Pending transaction removed';

  @override
  String get transactionsListUndoRestored => 'Transaction restored';

  @override
  String get transactionsListUndoFailed => 'Failed to undo transaction';

  @override
  String get settingsSectionDisplay => 'Display';

  @override
  String get settingsSectionConnection => 'Connection';

  @override
  String get settingsSectionDataManagement => 'Data Management';

  @override
  String get settingsSectionSecurity => 'Security';

  @override
  String get settingsSectionDangerZone => 'Danger Zone';

  @override
  String get settingsThemeLabel => 'Theme';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsProxyHeadersLabel => 'Custom Proxy Headers';

  @override
  String get settingsPrivacyHideAmountsLabel => 'Hide amounts';

  @override
  String get settingsPrivacyHideAmountsContent =>
      'Mask money values across the app';

  @override
  String get settingsBiometricLabel => 'Biometric Lock';

  @override
  String get settingsBiometricEnable => 'Enable biometric lock?';

  @override
  String get settingsBiometricEnableContent =>
      'Require biometric authentication when resuming the app.';

  @override
  String get settingsCheckForUpdates => 'Check for Updates';

  @override
  String get settingsUpdateAvailableTitle => 'Update Available';

  @override
  String settingsUpdateAvailableContent(String version) {
    return 'Version $version is available. Update now?';
  }

  @override
  String get settingsUpdateNewerVersionFallback => 'a newer version';

  @override
  String get settingsUpdateNow => 'Update Now';

  @override
  String get settingsNoUpdateAvailable => 'You\'re on the latest version.';

  @override
  String get settingsUpdateError => 'Could not check for updates.';

  @override
  String get settingsClearDataTitle => 'Clear cache';

  @override
  String get settingsClearDataContent =>
      'Clear the downloaded data from this device. Changes waiting to sync are kept.';

  @override
  String get settingsClearData => 'Clear Data';

  @override
  String get settingsClearDataSuccess => 'Local data cleared';

  @override
  String get settingsDeleteAccountTitle => 'Delete Account';

  @override
  String get settingsDeleteAccount => 'Delete Account';

  @override
  String get settingsSignOutTitle => 'Sign Out';

  @override
  String get settingsSignOutContent => 'Are you sure you want to sign out?';

  @override
  String get settingsSignOut => 'Sign Out';

  @override
  String get settingsDebugLogs => 'Debug Logs';

  @override
  String get ssoOnboardingTitle => 'Link Your Account';

  @override
  String get ssoOnboardingTabLink => 'Link existing';

  @override
  String get ssoOnboardingTabCreate => 'Create new';

  @override
  String get ssoOnboardingFirstNameLabel => 'First Name';

  @override
  String get ssoOnboardingLastNameLabel => 'Last Name';

  @override
  String get ssoOnboardingLinkButton => 'Link Account';

  @override
  String get ssoOnboardingCreateButton => 'Create Account';

  @override
  String get ssoOnboardingAcceptInvitation => 'Accept Invitation';

  @override
  String get calendarTitle => 'Account Calendar';

  @override
  String get calendarAccountTypeSection => 'Account Type';

  @override
  String get calendarSegmentAssets => 'Assets';

  @override
  String get calendarSegmentLiabilities => 'Liabilities';

  @override
  String get calendarSelectAccount => 'Select Account';

  @override
  String get calendarMonthlyChange => 'Monthly Change';

  @override
  String get calendarNoTransactions => 'No transactions on this day';

  @override
  String get moreCalendar => 'Account Calendar';

  @override
  String get moreCalendarSubtitle => 'View monthly balance changes by account';

  @override
  String get moreRecentTransactions => 'Recent Transactions';

  @override
  String get moreRecentTransactionsSubtitle =>
      'View recent transactions across all accounts';

  @override
  String get biometricTitle => 'App Locked';

  @override
  String get biometricSubtitle => 'Authenticate to continue';

  @override
  String get biometricUnlock => 'Unlock';

  @override
  String get biometricAuthenticating => 'Authenticating…';

  @override
  String get biometricLogOut => 'Log out';

  @override
  String get backendConfigTitle => 'Configuration';

  @override
  String get backendConfigSubtitle => 'Update your Sure server URL';

  @override
  String get backendConfigExampleUrlsLabel => 'Example URLs';

  @override
  String get backendConfigUrlLabel => 'Sure server URL';

  @override
  String get backendConfigUrlHint => 'https://app.sure.am';

  @override
  String get backendConfigProxyHeadersLabel => 'Custom proxy headers';

  @override
  String get backendConfigProxyHeadersSubtitle =>
      'Optional headers for a reverse proxy or auth gateway';

  @override
  String backendConfigProxyHeadersCount(int count) {
    return '$count configured';
  }

  @override
  String get backendConfigTesting => 'Testing…';

  @override
  String get backendConfigTestButton => 'Test Connection';

  @override
  String get backendConfigContinueButton => 'Continue';

  @override
  String get backendConfigChangeHint =>
      'You can change this later in the settings.';

  @override
  String get recentTransactionsTitle => 'Recent Transactions';

  @override
  String get recentTransactionsEmpty => 'No Transactions';

  @override
  String recentTransactionsUncategorizedCount(int count) {
    return 'Uncategorized ($count)';
  }

  @override
  String get recentTransactionsNoUncategorized =>
      'No uncategorized transactions';

  @override
  String get recentTransactionsDisplayLimit => 'Display Limit';

  @override
  String recentTransactionsShowN(int count) {
    return 'Show $count';
  }

  @override
  String get recentTransactionsPullToRefresh => 'Pull to refresh';

  @override
  String get logViewerTitle => 'Debug Logs';

  @override
  String get logViewerFilterAll => 'All';

  @override
  String get logViewerFilterInfo => 'Info';

  @override
  String get logViewerFilterWarning => 'Warning';

  @override
  String get logViewerFilterError => 'Error';

  @override
  String get logViewerFilterDebug => 'Debug';

  @override
  String get logViewerAutoScrollEnable => 'Enable auto-scroll';

  @override
  String get logViewerAutoScrollDisable => 'Disable auto-scroll';

  @override
  String get logViewerCopyLogs => 'Copy logs';

  @override
  String get logViewerClearLogs => 'Clear logs';

  @override
  String get logViewerLogsCopied => 'Logs copied to clipboard';

  @override
  String get logViewerEmpty => 'No logs yet';

  @override
  String get connectivityOffline => 'You are offline';

  @override
  String connectivityPendingSync(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions pending sync',
      one: '$count transaction pending sync',
    );
    return '$_temp0';
  }

  @override
  String get connectivitySyncNow => 'Sync Now';

  @override
  String get proxyHeadersAddHeader => 'Add header';

  @override
  String get proxyHeadersNameLabel => 'Header name';

  @override
  String get proxyHeadersNameHint => 'X-Auth-Token';

  @override
  String get proxyHeadersValueLabel => 'Header value';

  @override
  String get proxyHeadersRemove => 'Remove header';

  @override
  String get accountDetailRefreshTooltip => 'Refresh account details';

  @override
  String get accountDetailRecentBalanceHistory => 'Balance · 7 days';

  @override
  String get accountDetailSavings => 'Savings account';

  @override
  String get accountDetailChecking => 'Checking account';

  @override
  String get accountDetailDraft => 'Draft';

  @override
  String get accountDetailDisabled => 'Disabled';

  @override
  String get accountDetailTopHoldings => 'Top holdings';

  @override
  String get accountDetailHoldingFallback => 'Holding';

  @override
  String accountDetailCashChip(String amount) {
    return 'Cash $amount';
  }

  @override
  String get biometricLockFailedRetry =>
      'Authentication failed. Tap Unlock to try again.';

  @override
  String get settingsBiometricVerifyReason =>
      'Verify biometric to enable app lock';

  @override
  String get settingsBiometricFailed => 'Biometric authentication failed.';

  @override
  String get settingsUpdateOpenStoreError => 'Unable to open store link';

  @override
  String get settingsClearDataFailed => 'Failed to clear local data.';

  @override
  String get settingsClearDataSuccessDetailed =>
      'Local data cleared successfully. Pull to refresh to sync from server.';

  @override
  String get settingsContactOpenLinkError => 'Unable to open link';

  @override
  String get settingsResetAccountContent =>
      'Resetting your account will delete all your accounts, categories, merchants, tags, and other data, but keep your user account intact.\n\nThis action cannot be undone. Are you sure?';

  @override
  String get settingsResetAccount => 'Reset Account';

  @override
  String get settingsResetAccountInitiated =>
      'Account reset has been initiated. This may take a moment.';

  @override
  String get settingsResetAccountFailed => 'Failed to reset account';

  @override
  String get settingsDeleteAccountConfirmContent =>
      'Deleting your account will permanently remove all your data and cannot be undone.\n\nAre you sure you want to delete your account?';

  @override
  String get settingsDeleteAccountFailed => 'Failed to delete account';

  @override
  String get settingsProxyHeadersNote =>
      'Headers are sent by the app with API requests. External browser SSO pages may not receive them.';

  @override
  String get settingsProxyHeadersSaved => 'Custom proxy headers saved';

  @override
  String get settingsProxyHeadersSaveFailed =>
      'Failed to save custom proxy headers.';

  @override
  String settingsAppVersion(String version) {
    return 'App Version: $version';
  }

  @override
  String get settingsCheckForUpdatesSubtitle =>
      'See if a newer version is available';

  @override
  String get settingsContactUs => 'Contact us';

  @override
  String get settingsDebugLogsSemantics => 'Open debug logs';

  @override
  String get settingsDebugLogsSubtitle => 'View app diagnostic logs';

  @override
  String get settingsGroupByAccountType => 'Group by Account Type';

  @override
  String get settingsGroupByAccountTypeSubtitle =>
      'Group accounts by type (Crypto, Bank, etc.)';

  @override
  String get settingsProxyHeadersTileTitle => 'Custom proxy headers';

  @override
  String get settingsProxyHeadersTileSubtitleEmpty =>
      'Optional headers for a reverse proxy or auth gateway';

  @override
  String settingsProxyHeadersTileSubtitleCount(int count) {
    return '$count configured';
  }

  @override
  String get settingsClearDataTileSubtitle =>
      'Clear downloaded transactions and accounts';

  @override
  String get settingsResetAccountTileSubtitle =>
      'Delete all accounts, categories, merchants, and tags but keep your user account';

  @override
  String get settingsDeleteAccountTileSubtitle =>
      'Permanently remove all your data. This cannot be undone.';

  @override
  String get settingsUserFallback => 'User';

  @override
  String chatListDeleteMultiContent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count chats? This cannot be undone.',
      one: 'Delete $count chat? This cannot be undone.',
    );
    return '$_temp0';
  }

  @override
  String get chatListDeletedSuccess => 'Chats deleted';

  @override
  String get chatListDeleteFailed => 'Failed to delete chats';

  @override
  String get chatListIncomplete =>
      'Some chats may be missing. The list didn\'t finish loading.';

  @override
  String get chatListError => 'Failed to load chats';

  @override
  String get chatListJustNow => 'Just now';

  @override
  String chatListDeleteSingleContent(String title) {
    return 'Are you sure you want to delete \"$title\"?';
  }

  @override
  String get loginSignUpOpenError => 'Unable to open sign up page';

  @override
  String get loginApiKeyDialogTitle => 'API Key Login';

  @override
  String get loginApiKeyDialogBody => 'Enter your API key to sign in.';

  @override
  String get loginApiKeyInvalid => 'Invalid API key';

  @override
  String get loginApiKeySignIn => 'Sign In';

  @override
  String get loginDemoOrSignUpPrefix => 'Demo account or ';

  @override
  String get loginSignUpLink => 'Sign Up';

  @override
  String get loginSignUpSuffix => '!';

  @override
  String get loginMfaInfo =>
      'Two-factor authentication is enabled. Enter your code.';

  @override
  String get loginMfaCodeRequired => 'Please enter your authentication code';

  @override
  String get loginOrDivider => 'or';

  @override
  String get loginServerUrlHeading => 'Sure server URL:';

  @override
  String get loginApiKeyLoginButton => 'API-Key Login';

  @override
  String get loginBackendSettingsTooltip => 'Backend Settings';

  @override
  String get transactionEditSessionExpired =>
      'Session expired. Please login again.';

  @override
  String get transactionEditUpdated => 'Transaction updated';

  @override
  String get transactionEditUpdateFailed => 'Failed to update transaction';

  @override
  String transactionEditNameMaxLength(int max) {
    return 'Name must be $max characters or fewer';
  }

  @override
  String get transactionEditNameInvalidChars =>
      'Name contains unsupported characters';

  @override
  String transactionEditNotesMaxLength(int max) {
    return 'Notes must be $max characters or fewer';
  }

  @override
  String get transactionEditNotesInvalidChars =>
      'Notes contain unsupported characters';

  @override
  String get transactionEditNoCategory => 'No category';

  @override
  String get transactionEditCurrentCategory => 'Current category';

  @override
  String get transactionEditNoMerchant => 'No merchant';

  @override
  String get transactionEditCurrentMerchant => 'Current merchant';

  @override
  String get transactionEditNoTags => 'No tags available';

  @override
  String get transactionEditUnknownTag => 'Unknown tag';

  @override
  String get transactionEditSyncedOnly =>
      'Only synced transactions can be edited from mobile.';

  @override
  String get transactionEditCategoryHelper => 'Choose a replacement category';

  @override
  String get transactionEditMerchantHelper => 'Choose a replacement merchant';

  @override
  String get transactionFormSessionExpired =>
      'Session expired. Please login again.';

  @override
  String get transactionFormAmountRequiredPrompt => 'Please enter an amount';

  @override
  String get transactionFormAmountInvalidNumber =>
      'Please enter a valid number';

  @override
  String get transactionFormAmountTooSmall => 'Amount must be greater than 0';

  @override
  String get transactionFormCreateSuccessOnline =>
      'Transaction created successfully';

  @override
  String get transactionFormCreateSuccessOffline =>
      'Transaction saved (will sync when online)';

  @override
  String get transactionFormCreateFailed => 'Failed to create transaction';

  @override
  String transactionFormGenericError(String error) {
    return 'Error: $error';
  }

  @override
  String get transactionFormLess => 'Less';

  @override
  String get transactionFormMore => 'More';

  @override
  String get transactionFormDateHelper => 'Optional (default: today)';

  @override
  String get transactionFormNameHelper => 'Optional (default: SureApp)';

  @override
  String get transactionFormCategoryLoading => 'Loading categories…';

  @override
  String get transactionFormCategoryHelper => 'Optional';

  @override
  String get transactionFormNoCategory => 'No category';

  @override
  String get transactionFormCreateButton => 'Create Transaction';

  @override
  String get transactionFormAmountHelper => 'Required';

  @override
  String get logViewerClearConfirm =>
      'Are you sure you want to clear all logs?';

  @override
  String get logViewerClear => 'Clear';

  @override
  String get chatConversationEditTitle => 'Edit Title';

  @override
  String get chatConversationTitleLabel => 'Chat Title';

  @override
  String get chatConversationRefreshTooltip => 'Refresh';

  @override
  String get chatConversationLoadError => 'Failed to load chat';

  @override
  String get navEnableAiChatTitle => 'Turn on AI Chat?';

  @override
  String get navEnableAiChatContent =>
      'AI Chat is currently disabled in your account settings. Would you like to turn it on now?';

  @override
  String get navEnableAiChatNotNow => 'Not now';

  @override
  String get navEnableAiChatConfirm => 'Turn on AI';

  @override
  String get navEnableAiChatFailed => 'Unable to enable AI right now.';

  @override
  String get transactionsListEditTooltip => 'Edit transaction';

  @override
  String get connectivitySignInToSync => 'Please sign in to sync transactions';

  @override
  String get connectivitySyncSuccess => 'Transactions synced successfully';

  @override
  String get connectivitySyncFailed =>
      'Failed to sync transactions. Please try again.';

  @override
  String get connectivityAuthFailed =>
      'Unable to authenticate. Please try again.';

  @override
  String ssoOnboardingSignedInAs(String email) {
    return 'Signed in as $email';
  }

  @override
  String get ssoOnboardingGoogleVerified => 'Google account verified';

  @override
  String get ssoOnboardingLinkCredentialsNote =>
      'Enter your existing account credentials to link with Google Sign-In.';

  @override
  String get ssoOnboardingPendingInvitationNote =>
      'You have a pending invitation. Accept it to join an existing household.';

  @override
  String get ssoOnboardingCreateIdentityNote =>
      'Create a new account using your Google identity.';

  @override
  String get ssoOnboardingFirstNameRequired => 'First name is required';

  @override
  String get ssoOnboardingLastNameRequired => 'Last name is required';

  @override
  String get backendConfigTimeout =>
      'Connection timeout. Please check the URL and try again.';

  @override
  String get backendConfigSuccess => 'Connection successful!';

  @override
  String backendConfigServerError(int code) {
    return 'Server responded with status $code. Please check if this is a Sure backend server.';
  }

  @override
  String backendConfigConnectionFailed(String error) {
    return 'Connection failed: $error';
  }

  @override
  String backendConfigSaveFailed(String error) {
    return 'Failed to save URL: $error';
  }

  @override
  String get backendConfigUrlRequired => 'Please enter a backend URL';

  @override
  String get backendConfigUrlScheme =>
      'URL must start with http:// or https://';

  @override
  String get backendConfigUrlInvalid => 'Please enter a valid URL';

  @override
  String get backendConfigHeadersHelp =>
      'Headers are sent by the app with API requests. External browser SSO pages may not receive them.';

  @override
  String get recentTransactionsUnknownAccount => 'Unknown Account';

  @override
  String get accountDetailUnavailable =>
      'Account details are temporarily unavailable';

  @override
  String chatListMinutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String chatListHoursAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String chatListDaysAgo(int days) {
    return '${days}d ago';
  }

  @override
  String get chatConversationStartFailed =>
      'Failed to start conversation. Please try again.';

  @override
  String get moreBudgets => 'Budgets';

  @override
  String get moreBudgetsSubtitle => 'Budgeted vs. actual spending by category';

  @override
  String get budgetsTitle => 'Budgets';

  @override
  String get budgetsPreviousMonth => 'Previous month';

  @override
  String get budgetsNextMonth => 'Next month';

  @override
  String get budgetsBudgeted => 'Budgeted';

  @override
  String get budgetsActual => 'Actual';

  @override
  String get budgetsRemaining => 'Remaining';

  @override
  String get budgetsIncome => 'Income';

  @override
  String budgetsExpectedIncome(String amount) {
    return 'Expected $amount';
  }

  @override
  String budgetsOfAmount(String amount) {
    return 'of $amount';
  }

  @override
  String budgetsAmountLeft(String amount) {
    return '$amount left';
  }

  @override
  String budgetsOverBy(String amount) {
    return '$amount over';
  }

  @override
  String budgetsRolledOver(String amount) {
    return '+$amount rolled over';
  }

  @override
  String get budgetsNoLimit => 'No budget';

  @override
  String get budgetsCategoriesTitle => 'Categories';

  @override
  String budgetsFilterOverBudget(int count) {
    return 'Over budget ($count)';
  }

  @override
  String get budgetsOverBudget => 'Over budget';

  @override
  String get budgetsNearLimit => 'Near limit';

  @override
  String budgetsBudgetNumber(int number) {
    return 'Budget $number';
  }

  @override
  String budgetsNoBudgetTitle(String month) {
    return 'No budget for $month';
  }

  @override
  String get budgetsNoBudgetMessage =>
      'Budgets are created in Sure on the web. Open Budgets there to set one up for this month.';

  @override
  String get budgetsNotSetUpMessage =>
      'No spending limits are set for this month yet. Set them up in Sure on the web.';

  @override
  String get budgetsNoCategories =>
      'No budgeted categories or spending this month.';

  @override
  String get budgetsOfflineTitle => 'You\'re offline';

  @override
  String get budgetsOfflineMessage =>
      'Connect to the internet to load this month\'s budget.';

  @override
  String get budgetsOfflineCached =>
      'Offline. Showing the figures loaded earlier.';

  @override
  String get budgetsRefreshFailed =>
      'Couldn\'t refresh. Showing the figures loaded earlier.';

  @override
  String get budgetsLoadFailed => 'Couldn\'t load budgets';

  @override
  String get budgetsSessionExpired =>
      'Your session has expired. Please sign in again.';

  @override
  String budgetCategoryTransactionsEmpty(String month) {
    return 'No transactions in this category for $month.';
  }

  @override
  String get budgetCategoryTransactionsLoadMore => 'Load more';

  @override
  String get budgetCategoryTransactionsLoadFailed =>
      'Couldn\'t load transactions';

  @override
  String get moreCashFlow => 'Cash Flow';

  @override
  String get moreCashFlowSubtitle => 'Income, spending and savings by category';

  @override
  String get cashFlowTitle => 'Cash Flow';

  @override
  String get cashFlowPeriodCurrentMonth => 'This month';

  @override
  String get cashFlowPeriodLastMonth => 'Last month';

  @override
  String get cashFlowPeriodLast30Days => 'Last 30 days';

  @override
  String get cashFlowPeriodLast90Days => 'Last 90 days';

  @override
  String get cashFlowPeriodCurrentYear => 'Year to date';

  @override
  String get cashFlowPeriodLast365Days => 'Last 365 days';

  @override
  String get cashFlowIncome => 'Income';

  @override
  String get cashFlowExpenses => 'Expenses';

  @override
  String get cashFlowNetSavings => 'Net savings';

  @override
  String cashFlowSavingsRate(String rate) {
    return '$rate savings rate';
  }

  @override
  String get cashFlowExpensesByCategory => 'Expenses by category';

  @override
  String get cashFlowIncomeByCategory => 'Income by category';

  @override
  String cashFlowShareOfExpenses(String percent) {
    return '$percent of expenses';
  }

  @override
  String cashFlowShareOfIncome(String percent) {
    return '$percent of income';
  }

  @override
  String get cashFlowEmpty => 'No income or expenses in this period';

  @override
  String get cashFlowEmptySubtitle => 'Try another period or pull to refresh.';

  @override
  String get cashFlowNoExpenses => 'No expenses in this period';

  @override
  String get cashFlowNoIncome => 'No income in this period';

  @override
  String get cashFlowLoadFailed => 'Couldn\'t load cash flow';

  @override
  String get cashFlowOffline =>
      'You\'re offline. Cash flow is calculated by your Sure server, so it needs a connection.';

  @override
  String get cashFlowOutdated => 'Outdated';

  @override
  String get cashFlowTransactionsEmpty => 'No transactions in this period';

  @override
  String get cashFlowTransactionsLoadFailed => 'Couldn\'t load transactions';

  @override
  String get splitBadge => 'Split';

  @override
  String get splitSectionTitle => 'Split entries';

  @override
  String get splitSectionDescription =>
      'This transaction has been split into the following entries.';

  @override
  String get splitChildTitle => 'Part of split';

  @override
  String get splitChildDescription =>
      'This entry is part of a split transaction. Edit the split to change it.';

  @override
  String get splitChildEditLocked =>
      'Split entries can\'t be edited directly. Use Edit split below.';

  @override
  String get splitStatusUnknownLocked =>
      'Checking whether this transaction is split. The fields stay locked until that finishes.';

  @override
  String get splitUncategorized => '(uncategorized)';

  @override
  String get splitTransactionButton => 'Split transaction';

  @override
  String get splitTransactionDescription =>
      'Split this transaction into multiple entries with different categories and amounts.';

  @override
  String get splitEditButton => 'Edit split';

  @override
  String get splitUnsplitButton => 'Unsplit';

  @override
  String get splitUnsplitTitle => 'Unsplit transaction';

  @override
  String get splitUnsplitConfirm =>
      'This will remove all split entries and restore the original transaction.';

  @override
  String get splitUnsplitSuccess => 'Transaction unsplit successfully';

  @override
  String get splitUnsplitFailed => 'Failed to unsplit transaction';

  @override
  String get splitOfflineNotice =>
      'Connect to the internet to load or edit split details.';

  @override
  String get splitLoadFailed => 'Couldn\'t load split details.';

  @override
  String get splitEditorNewTitle => 'Split transaction';

  @override
  String get splitEditorEditTitle => 'Edit split';

  @override
  String get splitEditorOriginalAmount => 'Original amount';

  @override
  String splitEditorRowLabel(int number) {
    return 'Split #$number';
  }

  @override
  String get splitEditorNameLabel => 'Name';

  @override
  String get splitEditorNamePlaceholder => 'Split name';

  @override
  String get splitEditorNameRequired => 'Name is required';

  @override
  String get splitEditorAmountLabel => 'Amount';

  @override
  String get splitEditorAmountHelper =>
      'Enter amounts in the same direction as the original transaction. Use a minus sign for a part that goes the other way.';

  @override
  String get splitEditorAmountRequired => 'Amount is required';

  @override
  String get splitEditorAmountInvalid => 'Enter a valid amount';

  @override
  String get splitEditorAmountZero => 'Amount can\'t be zero';

  @override
  String splitEditorAmountTooPrecise(int decimals) {
    return 'Use at most $decimals decimal places';
  }

  @override
  String get splitEditorCategoryLabel => 'Category';

  @override
  String get splitEditorAddRow => 'Add split';

  @override
  String get splitEditorRemoveRow => 'Remove split';

  @override
  String get splitEditorRemaining => 'Remaining';

  @override
  String get splitEditorAmountsMustMatch =>
      'Split amounts must equal the original transaction amount.';

  @override
  String get splitEditorSubmitNew => 'Split transaction';

  @override
  String get splitEditorSubmitEdit => 'Update split';

  @override
  String get splitEditorSaved => 'Transaction split successfully';

  @override
  String get splitEditorUpdated => 'Split updated successfully';

  @override
  String get splitEditorSaveFailed => 'Failed to save split';

  @override
  String get splitEditorOffline =>
      'You\'re offline. Splits can only be saved while connected.';

  @override
  String get transactionsListSplitDeleteBlocked =>
      'Unsplit this transaction before deleting it.';

  @override
  String get transactionsListSplitStatusUnknown =>
      'Couldn\'t check whether this transaction is split. Please try again.';

  @override
  String get netWorthTitle => 'Net Worth';

  @override
  String get navActivity => 'Activity';

  @override
  String get chartMarketValue => 'Market value';

  @override
  String get chartNetCapital => 'Net capital';

  @override
  String get chartReturn => 'Return';

  @override
  String get chartEstimate => 'Estimated';

  @override
  String get chartTotal => 'Total';

  @override
  String get returnUnavailable => 'Return unavailable';

  @override
  String get bankAccountType => 'Bank Account';

  @override
  String get creditCardType => 'Credit Card';

  @override
  String get investmentType => 'Investment';

  @override
  String get loanType => 'Loan';

  @override
  String get propertyType => 'Property';

  @override
  String get vehicleType => 'Vehicle';

  @override
  String get otherAssetType => 'Other Asset';

  @override
  String get otherLiabilityType => 'Other Liability';

  @override
  String get positionUnitCost => 'Average cost';

  @override
  String get positionUnits => 'Units';

  @override
  String get positionSnapshotDate => 'Position date';

  @override
  String get positionAcquisition => 'Acquisition';

  @override
  String get introTitle => 'Getting started';

  @override
  String get introPending => 'The guided introduction will be available soon.';

  @override
  String get introAssistant => 'Open assistant';

  @override
  String get activityUnavailable => 'Could not load this information.';

  @override
  String get performanceValue => 'Value';

  @override
  String get performanceScope => 'All portfolios';

  @override
  String get performancePortfolios => 'Portfolios';

  @override
  String get performanceAccounts => 'Accounts';

  @override
  String get performanceWithCash => 'With cash';

  @override
  String performanceCoverage(int count, int total) {
    return 'History · $count/$total days';
  }

  @override
  String performanceLastVerified(String date) {
    return 'Return verified through $date';
  }

  @override
  String get performanceHistoryDetails => 'Calculation details';

  @override
  String get chartWalletsAll => 'All';

  @override
  String get chartZeroExplain =>
      'No new activity reported. The last zero balance is carried forward pending a new statement.';

  @override
  String chartConfirmedDays(int count) {
    return '$count complete';
  }

  @override
  String chartZeroDays(int count) {
    return '$count carried at zero';
  }

  @override
  String chartUncertainDays(int count) {
    return '$count incomplete';
  }

  @override
  String get chartKey => 'Reading the chart';

  @override
  String get chartSolid => 'Complete or zero carried forward';

  @override
  String get chartDashLabel => 'Partial or estimated';

  @override
  String chartReturnGuide(String date) {
    return 'The horizontal dashes extend the last known return on $date. Later days are excluded from the calculation.';
  }

  @override
  String get chartGap => 'No usable data';

  @override
  String get performanceObservedAccounts =>
      'Each portfolio is included from its first available record.';

  @override
  String get performanceOnlyDay => '1 verified day';

  @override
  String get performanceInRange => 'Observed gain';

  @override
  String performanceOpening(String date) {
    return 'Opening on $date';
  }

  @override
  String performanceCheckAccount(String account, String date) {
    return '$account · Check movements on $date';
  }

  @override
  String get loadingState => 'Loading';

  @override
  String get cryptoAccountType => 'Crypto';

  @override
  String get portfolioSelector => 'Portfolio';

  @override
  String get positionPriceChange => 'Price change';

  @override
  String get priceChangeShort => 'Market';

  @override
  String get verifiedPositionGain => 'Verified gain';

  @override
  String get portfolioTotalValue => 'Portfolio value';

  @override
  String positionQuoteAsOf(String date) {
    return 'Price as of $date';
  }

  @override
  String get positionCoverageExplanation =>
      'Data is incomplete for the selected period. Gain and return are calculated only for the dates shown.';

  @override
  String valuationAsOf(String date) {
    return 'As of $date';
  }

  @override
  String get positionValuationHistory => 'Portfolio valuation prices';

  @override
  String get budgetsSharedEnvelope => 'Shared envelope';

  @override
  String get portfolioCurrentValue => 'Current value';

  @override
  String get portfolioPartialCash => 'Partial cash balances';

  @override
  String get portfolioPartialValue => 'Partial data';

  @override
  String get chartDashes =>
      'Dashes indicate an incomplete or estimated value. A break indicates that no usable data is available.';

  @override
  String chartMissingRecords(String account, String dates) {
    return '$account · Missing records for $dates';
  }

  @override
  String chartLastRecord(String date) {
    return 'Last record on $date';
  }

  @override
  String portfolioMixedDates(String first, String last) {
    return 'Data from $first to $last';
  }

  @override
  String get includeCash => 'Include cash';

  @override
  String cashAtClose(String date, String amount) {
    return 'Cash as of $date · $amount';
  }

  @override
  String get loadingFailed => 'Unable to load data';

  @override
  String get refreshFailed => 'Refresh failed';

  @override
  String get transactionSavedLocally =>
      'Saved on this device. Waiting to sync.';

  @override
  String get calendarShortTitle => 'Calendar';

  @override
  String get calendarHistoryUnavailable =>
      'History unavailable for this period';

  @override
  String get calendarNetMovements => 'Net movements';

  @override
  String get budgetsNoAvailableEnvelope => 'Out of budget';

  @override
  String get budgetsLimitReached => 'Reached';

  @override
  String get syncPending => 'Waiting to sync';

  @override
  String get syncDeleting => 'Waiting to delete';

  @override
  String get syncFailed => 'Sync failed';

  @override
  String get performancePartialReturn => 'Reconciled days only';

  @override
  String get activityYesterday => 'Yesterday';

  @override
  String get performanceWeekShort => '7D';

  @override
  String get performanceYearShort => '1Y';

  @override
  String get performanceTotalInvested => 'Total invested';

  @override
  String get positionFullHistoryGain => 'Gain over available history';

  @override
  String positionWalletBreakdown(int count) {
    return 'Holdings ($count wallets)';
  }

  @override
  String get positionAdvancedDetails => 'Advanced details & trades';

  @override
  String get performanceRangeToday => 'Today';

  @override
  String get performanceRangeYtd => 'YTD';

  @override
  String get performanceMissingHoldingsHistory =>
      'Holdings history unavailable';

  @override
  String get performanceMissingPortfolioHistory =>
      'Portfolio history incomplete';

  @override
  String get sessionReconnect => 'Reconnect';

  @override
  String get providerAuthUnavailable => 'Sign-in methods unavailable';

  @override
  String get backendConfigPageReachable =>
      'Sign-in page reachable. The mobile API could not be verified.';

  @override
  String settingsFlareStoreUpdate(String version) {
    return 'Refresh the ForSure source in FlareStore to install version $version.';
  }

  @override
  String get dataRefreshing => 'Refreshing…';

  @override
  String get dataFetchedNow => 'Just fetched';

  @override
  String dataFetchedMinutes(int minutes) {
    return 'Fetched $minutes min ago';
  }

  @override
  String dataFetchedAt(String time) {
    return 'Fetched $time';
  }

  @override
  String get positionValuationPrice => 'Valuation';

  @override
  String get positionClosingPrices => 'Closing prices';

  @override
  String get positionPriceLow => 'Period low';

  @override
  String get positionPriceHigh => 'Period high';

  @override
  String get positionNoQuotes => 'No closing prices available for this period.';

  @override
  String get positionQuotesLoadFailed => 'Couldn’t load closing prices';

  @override
  String get positionSecurityInfo => 'Security information';

  @override
  String get positionExchange => 'Exchange';

  @override
  String get positionCountry => 'Country';

  @override
  String get positionWebsite => 'Website';

  @override
  String get positionTradeFee => 'Trade fee';

  @override
  String get positionPriceMonthShort => '1M';

  @override
  String get positionPriceQuarterShort => '3M';

  @override
  String get moreProjections => 'Projections & FIRE';

  @override
  String get moreProjectionsSubtitle => 'Compound interest, FIRE & Monte Carlo';

  @override
  String get projectionsTitle => 'Projections & FIRE';

  @override
  String get projectionsTabCompound => 'Compound';

  @override
  String get projectionsTabFire => 'FIRE';

  @override
  String get projectionsTabMonteCarlo => 'Monte Carlo';

  @override
  String get projectionsResetToLive => 'Reset to live Sure data';

  @override
  String get projectionsResetApplied => 'Parameters reset from your live data.';

  @override
  String get projectionsScenarioBase => 'Base';

  @override
  String get projectionsSaveScenario => 'Save';

  @override
  String get projectionsSaveScenarioTitle => 'Save scenario';

  @override
  String get projectionsScenarioNameLabel => 'Scenario name';

  @override
  String get projectionsScenarioNameHint => 'e.g. +300/mo, Bear market';

  @override
  String get projectionsLoadingLiveData => 'Loading cash flow averages…';

  @override
  String get projectionsPrefilledHint =>
      'Pre-filled · accounts & 12m cash flow';

  @override
  String get projectionsBasisInvested => 'Invested wealth';

  @override
  String get projectionsBasisNetWorth => 'Total net worth';

  @override
  String projectionsProjectedIn(int year) {
    return 'Projected wealth in $year';
  }

  @override
  String get projectionsRealDollarsTag => 'Today’s purchasing power';

  @override
  String get projectionsNominalTag => 'Nominal';

  @override
  String get projectionsAfterTax => 'Est. after tax';

  @override
  String get projectionsTotalContributed => 'Invested total';

  @override
  String get projectionsCompoundGains => 'Compound gains';

  @override
  String get projectionsMonthlyIncomeAtHorizon => 'Monthly income (SWR)';

  @override
  String get projectionsEffectiveRate => 'Effective annual rate';

  @override
  String projectionsInflectionCallout(int year, int years) {
    return 'Inflection point in $year (Year $years): annual compound gains overtake your yearly contributions.';
  }

  @override
  String get projectionsPrincipal => 'Initial';

  @override
  String get projectionsContributions => 'Contributions';

  @override
  String get projectionsGains => 'Gains';

  @override
  String get projectionsParameters => 'Parameters';

  @override
  String get projectionsStartingCapital => 'Starting capital';

  @override
  String get projectionsContributionStart =>
      'First contribution (simulation only)';

  @override
  String get projectionsContributionStartNow => 'This month';

  @override
  String get projectionsMonthlyContribution => 'Monthly contribution';

  @override
  String get projectionsExpectedReturn => 'Expected annual return';

  @override
  String get projectionsHorizon => 'Horizon';

  @override
  String projectionsYearsCount(int years) {
    return '$years years';
  }

  @override
  String get projectionsAdjustInflation => 'Adjust for inflation';

  @override
  String get projectionsAdjustInflationSubtitle =>
      'Show future wealth in today’s purchasing power';

  @override
  String get projectionsInflationRate => 'Expected inflation';

  @override
  String get projectionsTaxOnGains => 'Estimated tax on gains';

  @override
  String get projectionsFireNumber => 'FIRE number';

  @override
  String projectionsFireProgress(String percent) {
    return '$percent reached';
  }

  @override
  String get projectionsCurrentPassiveIncome => 'Current passive / mo';

  @override
  String get projectionsMonthlyExpenses => 'Monthly expenses';

  @override
  String get projectionsFireMilestones => 'FIRE milestones';

  @override
  String get projectionsLeanFire => 'Lean FIRE';

  @override
  String get projectionsLeanFireSubtitle => '75% of current expenses';

  @override
  String get projectionsCoastFire => 'Coast FIRE';

  @override
  String projectionsCoastFireSubtitle(int years) {
    return 'Stop saving today & hit FIRE in $years yrs';
  }

  @override
  String get projectionsFullFire => 'FIRE';

  @override
  String get projectionsFullFireSubtitle => '100% of current expenses';

  @override
  String get projectionsFatFire => 'Fat FIRE';

  @override
  String get projectionsFatFireSubtitle => '150% of current expenses';

  @override
  String get projectionsMilestoneReached => 'Reached';

  @override
  String get projectionsBeyondHorizon => '60+ yrs';

  @override
  String projectionsInYears(String years) {
    return 'In $years yrs';
  }

  @override
  String get projectionsFireAssumptions => 'FIRE assumptions';

  @override
  String get projectionsSafeWithdrawalRate => 'Safe withdrawal rate (SWR)';

  @override
  String get projectionsCurrentAge => 'Current age (optional)';

  @override
  String get projectionsSetAge => 'Set age';

  @override
  String projectionsAgeYears(int age) {
    return 'age $age';
  }

  @override
  String get projectionsYearsUnit => 'yrs';

  @override
  String get projectionsFireProbability => 'Probability of reaching FIRE';

  @override
  String projectionsSimulationsBadge(int count) {
    return '$count runs';
  }

  @override
  String get projectionsPessimistic => 'Pessimistic (P10)';

  @override
  String get projectionsMedian => 'Median (P50)';

  @override
  String get projectionsOptimistic => 'Optimistic (P90)';

  @override
  String get projectionsRiskProfile => 'Risk & volatility';

  @override
  String get projectionsVolatility => 'Annual volatility';

  @override
  String get projectionsProfileConservative => 'Conservative (8%)';

  @override
  String get projectionsProfileBalanced => 'Balanced (12%)';

  @override
  String get projectionsProfileEquities => 'Equities (16%)';

  @override
  String get projectionsProfileGrowthCrypto => 'Growth + Crypto (25%)';

  @override
  String projectionsMonteCarloNote(int count) {
    return 'Based on $count log-normal market trajectories using your expected return and volatility.';
  }

  @override
  String get byType => 'By type';

  @override
  String get investmentsTools => 'Wealth tools';

  @override
  String get rebalanceShort => 'Smart DCA';

  @override
  String get rebalanceTitle => 'Smart DCA Rebalancing';

  @override
  String get rebalanceSubtitle =>
      'Simulate how to move your portfolio toward your targets.';

  @override
  String get rebalanceContributionLabel => 'Contribution amount';

  @override
  String get rebalanceBuyOnly => 'Buy only';

  @override
  String get rebalanceFull => 'Buy and sell';

  @override
  String rebalanceTargetShort(String target) {
    return 'target $target';
  }

  @override
  String get concentrationTitle => 'Concentration';

  @override
  String concentrationSingleAlert(String label, String weight) {
    return '$label represents $weight of your portfolio.';
  }

  @override
  String concentrationTop3Alert(String weight) {
    return 'Top 3 positions represent $weight of your portfolio.';
  }

  @override
  String get moreFees => 'Fee Analyzer';

  @override
  String get moreFeesSubtitle => 'Paid fees, ETF TERs & compounded drag';

  @override
  String get feesTitle => 'Fee Analyzer';

  @override
  String get feesTabReal => 'Paid';

  @override
  String get feesTabOngoing => 'TER & fees';

  @override
  String get feesTabDrag => 'Impact';

  @override
  String get feesResetDefault => 'Reset default';

  @override
  String get feesTotalPaid => 'Total fees paid';

  @override
  String get feesTradingFees => 'Trading & brokerage';

  @override
  String get feesAccountBankFees => 'Account & bank fees';

  @override
  String get feesTradedVolume => 'Traded volume';

  @override
  String get feesVolumeRatio => 'Fee / volume';

  @override
  String get feesNoPaidFees => 'No fees recorded for this period.';

  @override
  String get feesByAccount => 'By account';

  @override
  String get feesBySecurity => 'By security';

  @override
  String feesEventCount(int count) {
    return '$count fee(s)';
  }

  @override
  String get feesWeightedRate => 'Weighted ongoing fee rate';

  @override
  String get feesEstimatedAnnualCost => 'Estimated yearly cost';

  @override
  String get feesTerVsWrapper => 'TER + Wrapper';

  @override
  String feesHighFeeAlert(int count) {
    return '$count high-fee position(s) or wrapper(s) detected (≥ 0.50%/yr).';
  }

  @override
  String get feesHoldingsTerHeader => 'Securities TER (tap to edit)';

  @override
  String get feesAccountsWrapperHeader => 'Account wrapper fees (tap to edit)';

  @override
  String get feesSourceCustom => 'Custom';

  @override
  String get feesSourceAuto => 'Auto TER';

  @override
  String get feesSourceUnset => 'Unset (0%)';

  @override
  String feesDragHeadline(int years) {
    return 'Compounded cost of fees over $years years';
  }

  @override
  String feesDragComparison(String current, String target) {
    return 'Current $current vs target $target';
  }

  @override
  String feesExtraFireDelay(int months) {
    return 'This fee gap delays your FIRE target by about $months month(s).';
  }

  @override
  String feesDragCurrentCurve(String rate) {
    return 'Current ($rate)';
  }

  @override
  String feesDragTargetCurve(String rate) {
    return 'Target ($rate)';
  }

  @override
  String get feesDragLostLabel => 'Lost to fees';

  @override
  String get feesTargetFeeRate => 'Target fee rate';

  @override
  String get scenarioSelector => 'Scenario';

  @override
  String get scenarioActive => 'Active';

  @override
  String get scenarioDraft => 'Draft';

  @override
  String get scenarioActions => 'Scenario actions';

  @override
  String get scenarioSaveCopy => 'Save a copy';

  @override
  String get scenarioMakeActive => 'Set as active';

  @override
  String get scenarioDiscardTitle => 'Discard draft?';

  @override
  String get scenarioDiscard => 'Discard draft';

  @override
  String get scenarioDeleteTitle => 'Delete this scenario?';

  @override
  String get scenarioConflictHint =>
      'This scenario changed on Sure. Discard the draft to reload it, or save a copy.';

  @override
  String scenarioFireComparison(String delta) {
    return 'Compared with active · FIRE $delta yr';
  }

  @override
  String scenarioAllocationComparison(String ticker, String delta) {
    return 'Compared with active · $ticker $delta pp';
  }

  @override
  String get filterGrouping => 'Grouping';

  @override
  String get filterPeriod => 'Period';

  @override
  String get filterSort => 'Sort';

  @override
  String get filterPortfolio => 'Portfolio';

  @override
  String get filterAccountType => 'Account type';

  @override
  String get filterCurrency => 'Currency';

  @override
  String get filterCategory => 'Category';

  @override
  String get scenarioDeactivate => 'Clear active scenario';

  @override
  String get filterLogLevel => 'Log level';

  @override
  String get filterOtherPeriods => 'Other periods';

  @override
  String get filterFilters => 'Filters';

  @override
  String get performanceTodayShort => 'Day';

  @override
  String get performanceYtdShort => 'YTD';

  @override
  String recentTransactionsUncategorizedShortCount(int count) {
    return 'Uncat. · $count';
  }

  @override
  String get projectionsCapitalSource => 'Capital source';

  @override
  String get projectionsCapitalManual => 'Entered amount';

  @override
  String get investmentsPositionsShort => 'Pos.';

  @override
  String get investmentsAllocationShort => 'Alloc.';

  @override
  String get investmentsPerformanceShort => 'Returns';
}
