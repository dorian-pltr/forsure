// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Swedish (`sv`).
class AppLocalizationsSv extends AppLocalizations {
  AppLocalizationsSv([String locale = 'sv']) : super(locale);

  @override
  String get appTitle => 'ForSure';

  @override
  String get commonCancel => 'Avbryt';

  @override
  String get commonSave => 'Spara';

  @override
  String get commonTryAgain => 'Försök igen';

  @override
  String get commonDelete => 'Radera';

  @override
  String get commonAll => 'Alla';

  @override
  String get commonRefresh => 'Uppdatera';

  @override
  String get commonClose => 'Stäng';

  @override
  String get commonUndo => 'Ångra';

  @override
  String get chatSuggestionNetWorth => 'Vad är min nettoförmögenhet just nu?';

  @override
  String get chatSuggestionSpending =>
      'Hur har mina utgifter förändrats den här månaden?';

  @override
  String get chatSuggestionSavings => 'Hur kan jag öka min sparkvot?';

  @override
  String get chatSuggestionExpenses =>
      'Vilka är mina största utgifter på sistone?';

  @override
  String get performanceCachedData => 'Sparade data';

  @override
  String get loginFailed =>
      'Det gick inte att logga in. Kontrollera dina uppgifter och försök igen.';

  @override
  String get loginCodeInvalid => 'Fel autentiseringskod. Försök igen.';

  @override
  String get loginNetworkFailed =>
      'Servern kan inte nås. Kontrollera anslutningen och serveradressen.';

  @override
  String get loginServerResponseInvalid =>
      'Servern gav ett oväntat svar. Kontrollera serveradressen.';

  @override
  String get loginSsoFailed =>
      'Inloggningen hos identitetsleverantören misslyckades. Försök igen.';

  @override
  String get backendConfigSaveUnavailable =>
      'Adressen kunde inte sparas. Försök igen.';

  @override
  String get loginEmailLabel => 'E-post';

  @override
  String get loginEmailRequired => 'E-post krävs';

  @override
  String get loginEmailInvalid => 'Ange en giltig e-postadress';

  @override
  String get loginPasswordLabel => 'Lösenord';

  @override
  String get loginPasswordRequired => 'Lösenord krävs';

  @override
  String get loginSignIn => 'Logga in';

  @override
  String get loginSignInWithGoogle => 'Logga in med Google';

  @override
  String get loginMfaLabel => 'Autentiseringskod';

  @override
  String get loginApiKeyLabel => 'API-nyckel';

  @override
  String get navHome => 'Hem';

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
  String get investmentsTitle => 'Investeringar';

  @override
  String get investmentsMenuSubtitle => 'Innehav, fördelning och avkastning';

  @override
  String get investmentsPositions => 'Innehav';

  @override
  String get investmentsAllocation => 'Fördelning';

  @override
  String get investmentsPerformance => 'Avkastning';

  @override
  String get investmentsNoAccounts => 'Inga investerings- eller kryptokonton';

  @override
  String get investmentsNoPositions =>
      'Inga innehav i den senaste ögonblicksbilden';

  @override
  String get investmentsUnavailable => 'Investeringsdata är inte tillgängliga.';

  @override
  String get investmentsSignIn =>
      'Logga in igen för att läsa in investeringar.';

  @override
  String investmentsSnapshot(String date) {
    return 'Innehav per $date';
  }

  @override
  String investmentsQuantity(String quantity) {
    return 'Antal $quantity';
  }

  @override
  String investmentsCost(String cost) {
    return 'Snittkostnad $cost';
  }

  @override
  String get forSureSaveConflict =>
      'Inställningarna ändrades på Sure. Kontrollera de uppdaterade värdena och försök igen.';

  @override
  String get forSureSaveUnavailable =>
      'Det gick inte att spara. Anslut till Sure och försök igen.';

  @override
  String get investmentsTargets => 'Målfördelning';

  @override
  String get investmentsTargetAllocation => 'Målfördelning';

  @override
  String get investmentsAddTicker => 'Lägg till ett värdepapper';

  @override
  String get investmentsTickerInvalid =>
      'Ange en unik symbol på högst 32 tecken.';

  @override
  String get investmentsWeightInvalid =>
      'Ange en vikt mellan 0 och 100 med högst fyra decimaler.';

  @override
  String get investmentsUseCurrentWeights => 'Använd nuvarande vikter';

  @override
  String investmentsTargetsTotal(String weight) {
    return 'Fördelat $weight av 100 %';
  }

  @override
  String investmentsTargetsRemaining(String weight) {
    return '$weight kvar att fördela';
  }

  @override
  String investmentsTargetsOver(String weight) {
    return 'Minska summan med $weight';
  }

  @override
  String get investmentsClearTargets => 'Rensa målen';

  @override
  String get investmentsInvalidTargets =>
      'Ange upp till 100 unika symboler med vikter som summerar till 100 %.';

  @override
  String get investmentsTargetSaveError =>
      'Det gick inte att spara målen på enheten.';

  @override
  String get investmentsTargetsUnavailable =>
      'Mål kräver en komplett uppsättning innehav i en valuta.';

  @override
  String get investmentsWeightBasis => 'Exklusive likvida medel';

  @override
  String investmentsCashExcluded(String amount) {
    return 'Exklusive likvida medel · $amount';
  }

  @override
  String investmentsTargetComparison(String target, String gap) {
    return 'Mål $target · Avvikelse $gap';
  }

  @override
  String get investmentsThisMonth => 'Den här månaden';

  @override
  String get investmentsYearToDate => 'Hittills i år';

  @override
  String get investmentsMarketChange =>
      'Marknadsförändring exklusive insättningar och uttag';

  @override
  String get navTransactions => 'Transaktioner';

  @override
  String get navSettings => 'Inställningar';

  @override
  String get navShowAmounts => 'Visa belopp';

  @override
  String get navIntro => 'Intro';

  @override
  String get navAssistant => 'Assistent';

  @override
  String get navMore => 'Mer';

  @override
  String get dashboardSyncError => 'Synkningen misslyckades';

  @override
  String get dashboardSyncFailed => 'Synkningen misslyckades. Försök igen.';

  @override
  String get dashboardRefreshing => 'Uppdaterar konton…';

  @override
  String get dashboardAccountsUpdated => 'Kontona har uppdaterats';

  @override
  String get dashboardSyncing => 'Synkar data från servern…';

  @override
  String get dashboardSynced => 'Synkat';

  @override
  String get dashboardErrorLoadingAccounts =>
      'Det gick inte att läsa in konton';

  @override
  String get dashboardNoAccounts => 'Inga konton än';

  @override
  String get dashboardNoAccountsSubtitle =>
      'Lägg till konton i webbappen för att se dem här.';

  @override
  String get dashboardFilterEmpty => 'Inga konton matchar det aktuella filtret';

  @override
  String get chatListTitle => 'Chattar';

  @override
  String get chatListNewChat => 'Ny chatt';

  @override
  String get chatListEmpty => 'Inga chattar än';

  @override
  String get chatListEmptySubtitle =>
      'Starta en konversation med din AI-assistent';

  @override
  String get chatListDeleteTitle => 'Radera chatt';

  @override
  String get chatConversationNewTitle => 'Ny konversation';

  @override
  String get chatConversationMessageHint =>
      'Fråga vad som helst om din ekonomi…';

  @override
  String chatConversationGreetingWithName(String firstName) {
    return 'Hej $firstName, vad kan jag hjälpa dig med?';
  }

  @override
  String get chatConversationGreetingNoName =>
      'Hej, vad kan jag hjälpa dig med?';

  @override
  String get transactionFormNewTitle => 'Ny transaktion';

  @override
  String get transactionFormTypeLabel => 'Typ';

  @override
  String get transactionFormTypeExpense => 'Utgift';

  @override
  String get transactionFormTypeIncome => 'Inkomst';

  @override
  String get transactionFormAmountLabel => 'Belopp';

  @override
  String get transactionFormAmountRequired => 'Belopp krävs';

  @override
  String get transactionFormAmountInvalid => 'Ange ett giltigt belopp';

  @override
  String get transactionFormDateLabel => 'Datum';

  @override
  String get transactionFormNameLabel => 'Namn';

  @override
  String get transactionFormCategoryLabel => 'Kategori';

  @override
  String get transactionEditTitle => 'Redigera transaktion';

  @override
  String get transactionEditNameLabel => 'Namn';

  @override
  String get transactionEditNameRequired => 'Namn krävs';

  @override
  String get transactionEditNotesLabel => 'Anteckningar';

  @override
  String get transactionEditCategoryLabel => 'Kategori';

  @override
  String get transactionEditMerchantLabel => 'Handlare';

  @override
  String get transactionEditTagsLabel => 'Taggar';

  @override
  String get transactionEditSaving => 'Sparar…';

  @override
  String get transactionsListDeleteTitle => 'Radera transaktion';

  @override
  String transactionsListDeleteSingleContent(String name) {
    return 'Vill du verkligen radera \"$name\"?';
  }

  @override
  String get transactionsListDeleteMultiTitle => 'Radera transaktioner';

  @override
  String get transactionsListDeleteMultiContent =>
      'Vill du verkligen radera de valda transaktionerna?';

  @override
  String get transactionsListEmpty => 'Inga transaktioner';

  @override
  String get transactionsListAuthFailed =>
      'Autentiseringen misslyckades: logga in igen';

  @override
  String get transactionsListNoTransactionsYet => 'Inga transaktioner än';

  @override
  String get transactionsListEmptyAddFirst =>
      'Tryck på + för att lägga till din första transaktion';

  @override
  String get transactionsListNoCategoryMatch =>
      'Inga transaktioner matchar den här kategorin';

  @override
  String get transactionsListRetry => 'Försök igen';

  @override
  String get transactionsListDeletedSuccess => 'Transaktionen har raderats';

  @override
  String get transactionsListSingleDeleteFailed =>
      'Det gick inte att radera transaktionen';

  @override
  String transactionsListDeletedMulti(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Raderade $count transaktioner',
      one: 'Raderade $count transaktion',
    );
    return '$_temp0';
  }

  @override
  String get transactionsListDeleteFailed =>
      'Det gick inte att radera transaktionerna';

  @override
  String get transactionsListDeleteNoToken =>
      'Det gick inte att radera: ingen åtkomsttoken';

  @override
  String get transactionsListUndoTitle => 'Ångra transaktion';

  @override
  String get transactionsListUndoRemovePending =>
      'Ta bort den här väntande transaktionen?';

  @override
  String get transactionsListUndoRestoreConfirm =>
      'Återställa den här transaktionen?';

  @override
  String get transactionsListUndoPendingRemoved =>
      'Den väntande transaktionen har tagits bort';

  @override
  String get transactionsListUndoRestored => 'Transaktionen har återställts';

  @override
  String get transactionsListUndoFailed =>
      'Det gick inte att ångra transaktionen';

  @override
  String get settingsSectionDisplay => 'Visning';

  @override
  String get settingsSectionConnection => 'Anslutning';

  @override
  String get settingsSectionDataManagement => 'Datahantering';

  @override
  String get settingsSectionSecurity => 'Säkerhet';

  @override
  String get settingsSectionDangerZone => 'Riskzon';

  @override
  String get settingsThemeLabel => 'Tema';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get settingsThemeLight => 'Ljust';

  @override
  String get settingsThemeDark => 'Mörkt';

  @override
  String get settingsProxyHeadersLabel => 'Anpassade proxyheaders';

  @override
  String get settingsPrivacyHideAmountsLabel => 'Dölj belopp';

  @override
  String get settingsPrivacyHideAmountsContent => 'Maskera belopp i hela appen';

  @override
  String get settingsBiometricLabel => 'Biometriskt lås';

  @override
  String get settingsBiometricEnable => 'Aktivera biometriskt lås?';

  @override
  String get settingsBiometricEnableContent =>
      'Kräv biometrisk autentisering när du återgår till appen.';

  @override
  String get settingsCheckForUpdates => 'Sök efter uppdateringar';

  @override
  String get settingsUpdateAvailableTitle => 'Uppdatering tillgänglig';

  @override
  String settingsUpdateAvailableContent(String version) {
    return 'Version $version finns tillgänglig. Vill du uppdatera nu?';
  }

  @override
  String get settingsUpdateNewerVersionFallback => 'en nyare version';

  @override
  String get settingsUpdateNow => 'Uppdatera nu';

  @override
  String get settingsNoUpdateAvailable => 'Du har den senaste versionen.';

  @override
  String get settingsUpdateError =>
      'Det gick inte att söka efter uppdateringar.';

  @override
  String get settingsClearDataTitle => 'Rensa cachen';

  @override
  String get settingsClearDataContent =>
      'Hämtade uppgifter tas bort från den här enheten. Ändringar som väntar på synkning sparas.';

  @override
  String get settingsClearData => 'Rensa data';

  @override
  String get settingsClearDataSuccess => 'Lokal data har rensats';

  @override
  String get settingsDeleteAccountTitle => 'Radera användarkonto';

  @override
  String get settingsDeleteAccount => 'Radera användarkonto';

  @override
  String get settingsSignOutTitle => 'Logga ut';

  @override
  String get settingsSignOutContent => 'Vill du verkligen logga ut?';

  @override
  String get settingsSignOut => 'Logga ut';

  @override
  String get settingsDebugLogs => 'Felsökningsloggar';

  @override
  String get ssoOnboardingTitle => 'Koppla ditt användarkonto';

  @override
  String get ssoOnboardingTabLink => 'Koppla befintligt';

  @override
  String get ssoOnboardingTabCreate => 'Skapa nytt';

  @override
  String get ssoOnboardingFirstNameLabel => 'Förnamn';

  @override
  String get ssoOnboardingLastNameLabel => 'Efternamn';

  @override
  String get ssoOnboardingLinkButton => 'Koppla användarkonto';

  @override
  String get ssoOnboardingCreateButton => 'Skapa användarkonto';

  @override
  String get ssoOnboardingAcceptInvitation => 'Acceptera inbjudan';

  @override
  String get calendarTitle => 'Kontokalender';

  @override
  String get calendarAccountTypeSection => 'Kontotyp';

  @override
  String get calendarSegmentAssets => 'Tillgångar';

  @override
  String get calendarSegmentLiabilities => 'Skulder';

  @override
  String get calendarSelectAccount => 'Välj konto';

  @override
  String get calendarMonthlyChange => 'Månadsförändring';

  @override
  String get calendarNoTransactions => 'Inga transaktioner den här dagen';

  @override
  String get moreCalendar => 'Kontokalender';

  @override
  String get moreCalendarSubtitle => 'Se månatliga saldoförändringar per konto';

  @override
  String get moreRecentTransactions => 'Senaste transaktioner';

  @override
  String get moreRecentTransactionsSubtitle =>
      'Se de senaste transaktionerna för alla konton';

  @override
  String get biometricTitle => 'Appen är låst';

  @override
  String get biometricSubtitle => 'Autentisera dig för att fortsätta';

  @override
  String get biometricUnlock => 'Lås upp';

  @override
  String get biometricAuthenticating => 'Autentiserar…';

  @override
  String get biometricLogOut => 'Logga ut';

  @override
  String get backendConfigTitle => 'Konfiguration';

  @override
  String get backendConfigSubtitle => 'Uppdatera adressen till din Sure-server';

  @override
  String get backendConfigExampleUrlsLabel => 'Exempeladresser';

  @override
  String get backendConfigUrlLabel => 'Adress till Sure-servern';

  @override
  String get backendConfigUrlHint => 'https://app.sure.am';

  @override
  String get backendConfigProxyHeadersLabel => 'Anpassade proxyheaders';

  @override
  String get backendConfigProxyHeadersSubtitle =>
      'Valfria headers för en omvänd proxy eller autentiseringsgateway';

  @override
  String backendConfigProxyHeadersCount(int count) {
    return '$count konfigurerade';
  }

  @override
  String get backendConfigTesting => 'Testar…';

  @override
  String get backendConfigTestButton => 'Testa anslutningen';

  @override
  String get backendConfigContinueButton => 'Fortsätt';

  @override
  String get backendConfigChangeHint =>
      'Du kan ändra detta senare i inställningarna.';

  @override
  String get recentTransactionsTitle => 'Senaste transaktioner';

  @override
  String get recentTransactionsEmpty => 'Inga transaktioner';

  @override
  String recentTransactionsUncategorizedCount(int count) {
    return 'Okategoriserade ($count)';
  }

  @override
  String get recentTransactionsNoUncategorized =>
      'Inga okategoriserade transaktioner';

  @override
  String get recentTransactionsDisplayLimit => 'Visningsgräns';

  @override
  String recentTransactionsShowN(int count) {
    return 'Visa $count';
  }

  @override
  String get recentTransactionsPullToRefresh => 'Dra nedåt för att uppdatera';

  @override
  String get logViewerTitle => 'Felsökningsloggar';

  @override
  String get logViewerFilterAll => 'Alla';

  @override
  String get logViewerFilterInfo => 'Info';

  @override
  String get logViewerFilterWarning => 'Varning';

  @override
  String get logViewerFilterError => 'Fel';

  @override
  String get logViewerFilterDebug => 'Felsökning';

  @override
  String get logViewerAutoScrollEnable => 'Aktivera automatisk rullning';

  @override
  String get logViewerAutoScrollDisable => 'Inaktivera automatisk rullning';

  @override
  String get logViewerCopyLogs => 'Kopiera loggar';

  @override
  String get logViewerClearLogs => 'Rensa loggar';

  @override
  String get logViewerLogsCopied => 'Loggarna har kopierats till urklipp';

  @override
  String get logViewerEmpty => 'Inga loggar än';

  @override
  String get connectivityOffline => 'Du är offline';

  @override
  String connectivityPendingSync(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transaktioner väntar på synkning',
      one: '$count transaktion väntar på synkning',
    );
    return '$_temp0';
  }

  @override
  String get connectivitySyncNow => 'Synka nu';

  @override
  String get proxyHeadersAddHeader => 'Lägg till header';

  @override
  String get proxyHeadersNameLabel => 'Headernamn';

  @override
  String get proxyHeadersNameHint => 'X-Auth-Token';

  @override
  String get proxyHeadersValueLabel => 'Headervärde';

  @override
  String get proxyHeadersRemove => 'Ta bort header';

  @override
  String get accountDetailRefreshTooltip => 'Uppdatera kontouppgifter';

  @override
  String get accountDetailRecentBalanceHistory => 'Saldo · 7 dagar';

  @override
  String get accountDetailSavings => 'Sparkonto';

  @override
  String get accountDetailChecking => 'Transaktionskonto';

  @override
  String get accountDetailDraft => 'Utkast';

  @override
  String get accountDetailDisabled => 'Inaktiverat';

  @override
  String get accountDetailTopHoldings => 'Största innehav';

  @override
  String get accountDetailHoldingFallback => 'Innehav';

  @override
  String accountDetailCashChip(String amount) {
    return 'Kontanter $amount';
  }

  @override
  String get biometricLockFailedRetry =>
      'Autentiseringen misslyckades. Tryck på Lås upp för att försöka igen.';

  @override
  String get settingsBiometricVerifyReason =>
      'Verifiera med biometri för att aktivera applåset';

  @override
  String get settingsBiometricFailed =>
      'Den biometriska autentiseringen misslyckades.';

  @override
  String get settingsUpdateOpenStoreError =>
      'Det gick inte att öppna länken till butiken';

  @override
  String get settingsClearDataFailed => 'Det gick inte att rensa lokal data.';

  @override
  String get settingsClearDataSuccessDetailed =>
      'Lokal data har rensats. Dra nedåt för att synka från servern.';

  @override
  String get settingsContactOpenLinkError => 'Det gick inte att öppna länken';

  @override
  String get settingsResetAccountContent =>
      'Om du återställer ditt användarkonto raderas alla dina konton, kategorier, handlare, taggar och annan data, men själva användarkontot finns kvar.\n\nDet går inte att ångra. Är du säker?';

  @override
  String get settingsResetAccount => 'Återställ användarkonto';

  @override
  String get settingsResetAccountInitiated =>
      'Återställningen har startats. Det kan ta en stund.';

  @override
  String get settingsResetAccountFailed =>
      'Det gick inte att återställa användarkontot';

  @override
  String get settingsDeleteAccountConfirmContent =>
      'Om du raderar ditt användarkonto tas all din data bort permanent. Det går inte att ångra.\n\nVill du verkligen radera ditt användarkonto?';

  @override
  String get settingsDeleteAccountFailed =>
      'Det gick inte att radera användarkontot';

  @override
  String get settingsProxyHeadersNote =>
      'Headers skickas av appen med API-anrop. SSO-sidor i extern webbläsare får dem kanske inte.';

  @override
  String get settingsProxyHeadersSaved => 'Anpassade proxyheaders har sparats';

  @override
  String get settingsProxyHeadersSaveFailed =>
      'Det gick inte att spara anpassade proxyheaders.';

  @override
  String settingsAppVersion(String version) {
    return 'Appversion: $version';
  }

  @override
  String get settingsCheckForUpdatesSubtitle =>
      'Se om en nyare version finns tillgänglig';

  @override
  String get settingsContactUs => 'Kontakta oss';

  @override
  String get settingsDebugLogsSemantics => 'Öppna felsökningsloggar';

  @override
  String get settingsDebugLogsSubtitle => 'Visa appens diagnostikloggar';

  @override
  String get settingsGroupByAccountType => 'Gruppera efter kontotyp';

  @override
  String get settingsGroupByAccountTypeSubtitle =>
      'Gruppera konton efter typ (krypto, bank osv.)';

  @override
  String get settingsProxyHeadersTileTitle => 'Anpassade proxyheaders';

  @override
  String get settingsProxyHeadersTileSubtitleEmpty =>
      'Valfria headers för en omvänd proxy eller autentiseringsgateway';

  @override
  String settingsProxyHeadersTileSubtitleCount(int count) {
    return '$count konfigurerade';
  }

  @override
  String get settingsClearDataTileSubtitle =>
      'Rensa hämtade transaktioner och konton';

  @override
  String get settingsResetAccountTileSubtitle =>
      'Radera alla konton, kategorier, handlare och taggar men behåll ditt användarkonto';

  @override
  String get settingsDeleteAccountTileSubtitle =>
      'Ta bort all din data permanent. Det går inte att ångra.';

  @override
  String get settingsUserFallback => 'Användare';

  @override
  String chatListDeleteMultiContent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Radera $count chattar? Det går inte att ångra.',
      one: 'Radera $count chatt? Det går inte att ångra.',
    );
    return '$_temp0';
  }

  @override
  String get chatListDeletedSuccess => 'Chattarna har raderats';

  @override
  String get chatListDeleteFailed => 'Det gick inte att radera chattarna';

  @override
  String get chatListIncomplete =>
      'Vissa chattar kan saknas. Listan lästes inte in helt.';

  @override
  String get chatListError => 'Det gick inte att läsa in chattar';

  @override
  String get chatListJustNow => 'Nyss';

  @override
  String chatListDeleteSingleContent(String title) {
    return 'Vill du verkligen radera \"$title\"?';
  }

  @override
  String get loginSignUpOpenError =>
      'Det gick inte att öppna registreringssidan';

  @override
  String get loginApiKeyDialogTitle => 'Inloggning med API-nyckel';

  @override
  String get loginApiKeyDialogBody => 'Ange din API-nyckel för att logga in.';

  @override
  String get loginApiKeyInvalid => 'Ogiltig API-nyckel';

  @override
  String get loginApiKeySignIn => 'Logga in';

  @override
  String get loginDemoOrSignUpPrefix => 'Demokonto eller ';

  @override
  String get loginSignUpLink => 'Registrera dig';

  @override
  String get loginSignUpSuffix => '!';

  @override
  String get loginMfaInfo =>
      'Tvåfaktorsautentisering är aktiverad. Ange din kod.';

  @override
  String get loginMfaCodeRequired => 'Ange din autentiseringskod';

  @override
  String get loginOrDivider => 'eller';

  @override
  String get loginServerUrlHeading => 'Adress till Sure-servern:';

  @override
  String get loginApiKeyLoginButton => 'Logga in med API-nyckel';

  @override
  String get loginBackendSettingsTooltip => 'Serverinställningar';

  @override
  String get transactionEditSessionExpired =>
      'Sessionen har gått ut. Logga in igen.';

  @override
  String get transactionEditUpdated => 'Transaktionen har uppdaterats';

  @override
  String get transactionEditUpdateFailed =>
      'Det gick inte att uppdatera transaktionen';

  @override
  String transactionEditNameMaxLength(int max) {
    return 'Namnet får vara högst $max tecken';
  }

  @override
  String get transactionEditNameInvalidChars =>
      'Namnet innehåller tecken som inte stöds';

  @override
  String transactionEditNotesMaxLength(int max) {
    return 'Anteckningarna får vara högst $max tecken';
  }

  @override
  String get transactionEditNotesInvalidChars =>
      'Anteckningarna innehåller tecken som inte stöds';

  @override
  String get transactionEditNoCategory => 'Ingen kategori';

  @override
  String get transactionEditCurrentCategory => 'Nuvarande kategori';

  @override
  String get transactionEditNoMerchant => 'Ingen handlare';

  @override
  String get transactionEditCurrentMerchant => 'Nuvarande handlare';

  @override
  String get transactionEditNoTags => 'Inga taggar tillgängliga';

  @override
  String get transactionEditUnknownTag => 'Okänd tagg';

  @override
  String get transactionEditSyncedOnly =>
      'Bara synkade transaktioner kan redigeras i mobilen.';

  @override
  String get transactionEditCategoryHelper => 'Välj en ny kategori';

  @override
  String get transactionEditMerchantHelper => 'Välj en ny handlare';

  @override
  String get transactionFormSessionExpired =>
      'Sessionen har gått ut. Logga in igen.';

  @override
  String get transactionFormAmountRequiredPrompt => 'Ange ett belopp';

  @override
  String get transactionFormAmountInvalidNumber => 'Ange ett giltigt tal';

  @override
  String get transactionFormAmountTooSmall => 'Beloppet måste vara större än 0';

  @override
  String get transactionFormCreateSuccessOnline => 'Transaktionen har skapats';

  @override
  String get transactionFormCreateSuccessOffline =>
      'Transaktionen har sparats (synkas när du är online)';

  @override
  String get transactionFormCreateFailed =>
      'Det gick inte att skapa transaktionen';

  @override
  String transactionFormGenericError(String error) {
    return 'Fel: $error';
  }

  @override
  String get transactionFormLess => 'Mindre';

  @override
  String get transactionFormMore => 'Mer';

  @override
  String get transactionFormDateHelper => 'Valfritt (standard: i dag)';

  @override
  String get transactionFormNameHelper => 'Valfritt (standard: SureApp)';

  @override
  String get transactionFormCategoryLoading => 'Läser in kategorier…';

  @override
  String get transactionFormCategoryHelper => 'Valfritt';

  @override
  String get transactionFormNoCategory => 'Ingen kategori';

  @override
  String get transactionFormCreateButton => 'Skapa transaktion';

  @override
  String get transactionFormAmountHelper => 'Obligatoriskt';

  @override
  String get logViewerClearConfirm => 'Vill du verkligen rensa alla loggar?';

  @override
  String get logViewerClear => 'Rensa';

  @override
  String get chatConversationEditTitle => 'Redigera titel';

  @override
  String get chatConversationTitleLabel => 'Chattitel';

  @override
  String get chatConversationRefreshTooltip => 'Uppdatera';

  @override
  String get chatConversationLoadError => 'Det gick inte att läsa in chatten';

  @override
  String get navEnableAiChatTitle => 'Aktivera AI-chatt?';

  @override
  String get navEnableAiChatContent =>
      'AI-chatt är för närvarande avstängd i dina kontoinställningar. Vill du aktivera den nu?';

  @override
  String get navEnableAiChatNotNow => 'Inte nu';

  @override
  String get navEnableAiChatConfirm => 'Aktivera AI';

  @override
  String get navEnableAiChatFailed => 'Det gick inte att aktivera AI just nu.';

  @override
  String get transactionsListEditTooltip => 'Redigera transaktion';

  @override
  String get connectivitySignInToSync => 'Logga in för att synka transaktioner';

  @override
  String get connectivitySyncSuccess => 'Transaktionerna har synkats';

  @override
  String get connectivitySyncFailed =>
      'Det gick inte att synka transaktionerna. Försök igen.';

  @override
  String get connectivityAuthFailed =>
      'Det gick inte att autentisera. Försök igen.';

  @override
  String ssoOnboardingSignedInAs(String email) {
    return 'Inloggad som $email';
  }

  @override
  String get ssoOnboardingGoogleVerified => 'Google-kontot har verifierats';

  @override
  String get ssoOnboardingLinkCredentialsNote =>
      'Ange uppgifterna för ditt befintliga användarkonto för att koppla det till Google-inloggning.';

  @override
  String get ssoOnboardingPendingInvitationNote =>
      'Du har en väntande inbjudan. Acceptera den för att gå med i ett befintligt hushåll.';

  @override
  String get ssoOnboardingCreateIdentityNote =>
      'Skapa ett nytt användarkonto med din Google-identitet.';

  @override
  String get ssoOnboardingFirstNameRequired => 'Förnamn krävs';

  @override
  String get ssoOnboardingLastNameRequired => 'Efternamn krävs';

  @override
  String get backendConfigTimeout =>
      'Anslutningen tog för lång tid. Kontrollera adressen och försök igen.';

  @override
  String get backendConfigSuccess => 'Anslutningen lyckades!';

  @override
  String backendConfigServerError(int code) {
    return 'Servern svarade med status $code. Kontrollera att det är en Sure-server.';
  }

  @override
  String backendConfigConnectionFailed(String error) {
    return 'Anslutningen misslyckades: $error';
  }

  @override
  String backendConfigSaveFailed(String error) {
    return 'Det gick inte att spara adressen: $error';
  }

  @override
  String get backendConfigUrlRequired => 'Ange en serveradress';

  @override
  String get backendConfigUrlScheme =>
      'Adressen måste börja med http:// eller https://';

  @override
  String get backendConfigUrlInvalid => 'Ange en giltig adress';

  @override
  String get backendConfigHeadersHelp =>
      'Headers skickas av appen med API-anrop. SSO-sidor i extern webbläsare får dem kanske inte.';

  @override
  String get recentTransactionsUnknownAccount => 'Okänt konto';

  @override
  String get accountDetailUnavailable =>
      'Kontouppgifterna är tillfälligt otillgängliga';

  @override
  String chatListMinutesAgo(int minutes) {
    return 'för $minutes min sedan';
  }

  @override
  String chatListHoursAgo(int hours) {
    return 'för $hours tim sedan';
  }

  @override
  String chatListDaysAgo(int days) {
    return 'för $days d sedan';
  }

  @override
  String get chatConversationStartFailed =>
      'Det gick inte att starta konversationen. Försök igen.';

  @override
  String get moreBudgets => 'Budgetar';

  @override
  String get moreBudgetsSubtitle =>
      'Budgeterat mot faktiskt utfall per kategori';

  @override
  String get budgetsTitle => 'Budgetar';

  @override
  String get budgetsPreviousMonth => 'Föregående månad';

  @override
  String get budgetsNextMonth => 'Nästa månad';

  @override
  String get budgetsBudgeted => 'Budgeterat';

  @override
  String get budgetsActual => 'Utfall';

  @override
  String get budgetsRemaining => 'Kvar';

  @override
  String get budgetsIncome => 'Inkomster';

  @override
  String budgetsExpectedIncome(String amount) {
    return 'Förväntat $amount';
  }

  @override
  String budgetsOfAmount(String amount) {
    return 'av $amount';
  }

  @override
  String budgetsAmountLeft(String amount) {
    return '$amount kvar';
  }

  @override
  String budgetsOverBy(String amount) {
    return '$amount över';
  }

  @override
  String budgetsRolledOver(String amount) {
    return '+$amount överfört';
  }

  @override
  String get budgetsNoLimit => 'Ingen budget';

  @override
  String get budgetsCategoriesTitle => 'Kategorier';

  @override
  String budgetsFilterOverBudget(int count) {
    return 'Över budget ($count)';
  }

  @override
  String get budgetsOverBudget => 'Över budget';

  @override
  String get budgetsNearLimit => 'Nära gränsen';

  @override
  String budgetsBudgetNumber(int number) {
    return 'Budget $number';
  }

  @override
  String budgetsNoBudgetTitle(String month) {
    return 'Ingen budget för $month';
  }

  @override
  String get budgetsNoBudgetMessage =>
      'Budgetar skapas i Sure på webben. Öppna Budgetar där för att skapa en för den här månaden.';

  @override
  String get budgetsNotSetUpMessage =>
      'Inga utgiftsgränser är satta för den här månaden än. Ställ in dem i Sure på webben.';

  @override
  String get budgetsNoCategories =>
      'Inga budgeterade kategorier eller utgifter den här månaden.';

  @override
  String get budgetsOfflineTitle => 'Du är offline';

  @override
  String get budgetsOfflineMessage =>
      'Anslut till internet för att läsa in den här månadens budget.';

  @override
  String get budgetsOfflineCached =>
      'Offline. Visar siffrorna som lästes in tidigare.';

  @override
  String get budgetsRefreshFailed =>
      'Kunde inte uppdatera. Visar siffrorna som lästes in tidigare.';

  @override
  String get budgetsLoadFailed => 'Kunde inte läsa in budgetar';

  @override
  String get budgetsSessionExpired => 'Din session har gått ut. Logga in igen.';

  @override
  String budgetCategoryTransactionsEmpty(String month) {
    return 'Inga transaktioner i den här kategorin för $month.';
  }

  @override
  String get budgetCategoryTransactionsLoadMore => 'Visa fler';

  @override
  String get budgetCategoryTransactionsLoadFailed =>
      'Kunde inte läsa in transaktioner';

  @override
  String get moreCashFlow => 'Kassaflöde';

  @override
  String get moreCashFlowSubtitle =>
      'Inkomster, utgifter och sparande per kategori';

  @override
  String get cashFlowTitle => 'Kassaflöde';

  @override
  String get cashFlowPeriodCurrentMonth => 'Den här månaden';

  @override
  String get cashFlowPeriodLastMonth => 'Förra månaden';

  @override
  String get cashFlowPeriodLast30Days => 'Senaste 30 dagarna';

  @override
  String get cashFlowPeriodLast90Days => 'Senaste 90 dagarna';

  @override
  String get cashFlowPeriodCurrentYear => 'Hittills i år';

  @override
  String get cashFlowPeriodLast365Days => 'Senaste 365 dagarna';

  @override
  String get cashFlowIncome => 'Inkomster';

  @override
  String get cashFlowExpenses => 'Utgifter';

  @override
  String get cashFlowNetSavings => 'Nettosparande';

  @override
  String cashFlowSavingsRate(String rate) {
    return 'Sparkvot: $rate';
  }

  @override
  String get cashFlowExpensesByCategory => 'Utgifter per kategori';

  @override
  String get cashFlowIncomeByCategory => 'Inkomster per kategori';

  @override
  String cashFlowShareOfExpenses(String percent) {
    return '$percent av utgifterna';
  }

  @override
  String cashFlowShareOfIncome(String percent) {
    return '$percent av inkomsterna';
  }

  @override
  String get cashFlowEmpty => 'Inga inkomster eller utgifter under perioden';

  @override
  String get cashFlowEmptySubtitle =>
      'Prova en annan period eller dra för att uppdatera.';

  @override
  String get cashFlowNoExpenses => 'Inga utgifter under perioden';

  @override
  String get cashFlowNoIncome => 'Inga inkomster under perioden';

  @override
  String get cashFlowLoadFailed => 'Kunde inte läsa in kassaflödet';

  @override
  String get cashFlowOffline =>
      'Du är offline. Kassaflödet beräknas av din Sure-server och kräver en anslutning.';

  @override
  String get cashFlowOutdated => 'Inaktuell';

  @override
  String get cashFlowTransactionsEmpty => 'Inga transaktioner under perioden';

  @override
  String get cashFlowTransactionsLoadFailed =>
      'Kunde inte läsa in transaktioner';

  @override
  String get splitBadge => 'Delad';

  @override
  String get splitSectionTitle => 'Delade poster';

  @override
  String get splitSectionDescription =>
      'Den här transaktionen har delats upp i följande poster.';

  @override
  String get splitChildTitle => 'Del av uppdelning';

  @override
  String get splitChildDescription =>
      'Den här posten är en del av en uppdelad transaktion. Redigera uppdelningen för att ändra den.';

  @override
  String get splitChildEditLocked =>
      'Delade poster kan inte redigeras direkt. Använd Redigera uppdelning nedan.';

  @override
  String get splitStatusUnknownLocked =>
      'Kontrollerar om transaktionen är uppdelad. Fälten är låsta tills det är klart.';

  @override
  String get splitUncategorized => '(okategoriserad)';

  @override
  String get splitTransactionButton => 'Dela upp transaktion';

  @override
  String get splitTransactionDescription =>
      'Dela upp transaktionen i flera poster med olika kategorier och belopp.';

  @override
  String get splitEditButton => 'Redigera uppdelning';

  @override
  String get splitUnsplitButton => 'Ta bort uppdelning';

  @override
  String get splitUnsplitTitle => 'Ta bort uppdelning';

  @override
  String get splitUnsplitConfirm =>
      'Detta tar bort alla delade poster och återställer den ursprungliga transaktionen.';

  @override
  String get splitUnsplitSuccess => 'Uppdelningen har tagits bort';

  @override
  String get splitUnsplitFailed => 'Det gick inte att ta bort uppdelningen';

  @override
  String get splitOfflineNotice =>
      'Anslut till internet för att läsa in eller redigera uppdelningar.';

  @override
  String get splitLoadFailed => 'Det gick inte att läsa in uppdelningen.';

  @override
  String get splitEditorNewTitle => 'Dela upp transaktion';

  @override
  String get splitEditorEditTitle => 'Redigera uppdelning';

  @override
  String get splitEditorOriginalAmount => 'Ursprungligt belopp';

  @override
  String splitEditorRowLabel(int number) {
    return 'Del $number';
  }

  @override
  String get splitEditorNameLabel => 'Namn';

  @override
  String get splitEditorNamePlaceholder => 'Namn på delen';

  @override
  String get splitEditorNameRequired => 'Namn krävs';

  @override
  String get splitEditorAmountLabel => 'Belopp';

  @override
  String get splitEditorAmountHelper =>
      'Ange belopp i samma riktning som den ursprungliga transaktionen. Använd minustecken för en del som går åt andra hållet.';

  @override
  String get splitEditorAmountRequired => 'Belopp krävs';

  @override
  String get splitEditorAmountInvalid => 'Ange ett giltigt belopp';

  @override
  String get splitEditorAmountZero => 'Beloppet kan inte vara noll';

  @override
  String splitEditorAmountTooPrecise(int decimals) {
    return 'Använd högst $decimals decimaler';
  }

  @override
  String get splitEditorCategoryLabel => 'Kategori';

  @override
  String get splitEditorAddRow => 'Lägg till del';

  @override
  String get splitEditorRemoveRow => 'Ta bort del';

  @override
  String get splitEditorRemaining => 'Återstår';

  @override
  String get splitEditorAmountsMustMatch =>
      'Delbeloppen måste vara lika med transaktionens ursprungliga belopp.';

  @override
  String get splitEditorSubmitNew => 'Dela upp transaktion';

  @override
  String get splitEditorSubmitEdit => 'Uppdatera uppdelning';

  @override
  String get splitEditorSaved => 'Transaktionen har delats upp';

  @override
  String get splitEditorUpdated => 'Uppdelningen har uppdaterats';

  @override
  String get splitEditorSaveFailed => 'Det gick inte att spara uppdelningen';

  @override
  String get splitEditorOffline =>
      'Du är offline. Uppdelningar kan bara sparas när du är ansluten.';

  @override
  String get transactionsListSplitDeleteBlocked =>
      'Ta bort uppdelningen innan du tar bort transaktionen.';

  @override
  String get transactionsListSplitStatusUnknown =>
      'Det gick inte att kontrollera om transaktionen är uppdelad. Försök igen.';

  @override
  String get netWorthTitle => 'Nettoförmögenhet';

  @override
  String get navActivity => 'Aktivitet';

  @override
  String get chartMarketValue => 'Marknadsvärde';

  @override
  String get chartNetCapital => 'Nettokapital';

  @override
  String get chartReturn => 'Avkastning';

  @override
  String get chartEstimate => 'Uppskattad';

  @override
  String get chartTotal => 'Totalt';

  @override
  String get returnUnavailable => 'Avkastning saknas';

  @override
  String get bankAccountType => 'Bankkonto';

  @override
  String get creditCardType => 'Kreditkort';

  @override
  String get investmentType => 'Investering';

  @override
  String get loanType => 'Lån';

  @override
  String get propertyType => 'Fastighet';

  @override
  String get vehicleType => 'Fordon';

  @override
  String get otherAssetType => 'Annan tillgång';

  @override
  String get otherLiabilityType => 'Annan skuld';

  @override
  String get positionUnitCost => 'Genomsnittligt pris';

  @override
  String get positionUnits => 'Antal';

  @override
  String get positionSnapshotDate => 'Positionsdatum';

  @override
  String get positionAcquisition => 'Anskaffning';

  @override
  String get introTitle => 'Kom igång';

  @override
  String get introPending =>
      'Den guidade introduktionen blir snart tillgänglig.';

  @override
  String get introAssistant => 'Öppna assistenten';

  @override
  String get activityUnavailable => 'Informationen kunde inte hämtas.';

  @override
  String get performanceValue => 'Värde';

  @override
  String get performanceScope => 'Alla portföljer';

  @override
  String get performancePortfolios => 'Portföljer';

  @override
  String get performanceAccounts => 'Konton';

  @override
  String get performanceWithCash => 'Med likvida medel';

  @override
  String performanceCoverage(int count, int total) {
    return 'Historik · $count/$total dagar';
  }

  @override
  String performanceLastVerified(String date) {
    return 'Avkastning verifierad till $date';
  }

  @override
  String get performanceHistoryDetails => 'Beräkningsdetaljer';

  @override
  String get chartWalletsAll => 'Alla';

  @override
  String get chartZeroExplain =>
      'Ingen ny aktivitet har rapporterats. Nollsaldot förs vidare tills nästa kontoutdrag kommer.';

  @override
  String chartConfirmedDays(int count) {
    return '$count fullständiga';
  }

  @override
  String chartZeroDays(int count) {
    return '$count med nollsaldo';
  }

  @override
  String chartUncertainDays(int count) {
    return '$count ofullständiga';
  }

  @override
  String get chartKey => 'Läs diagrammet';

  @override
  String get chartSolid => 'Fullständigt eller överfört nollsaldo';

  @override
  String get chartDashLabel => 'Delvis eller uppskattat';

  @override
  String chartReturnGuide(String date) {
    return 'Den horisontella streckade linjen visar den senast kända avkastningen den $date. Senare dagar ingår inte i beräkningen.';
  }

  @override
  String get chartGap => 'Underlag saknas';

  @override
  String get performanceObservedAccounts =>
      'Varje portfölj ingår från den första tillgängliga observationen.';

  @override
  String get performanceOnlyDay => '1 verifierad dag';

  @override
  String get performanceInRange => 'Observerad vinst';

  @override
  String performanceOpening(String date) {
    return 'Vid öppning den $date';
  }

  @override
  String performanceCheckAccount(String account, String date) {
    return '$account · Kontrollera rörelser den $date';
  }

  @override
  String get loadingState => 'Laddar';

  @override
  String get cryptoAccountType => 'Krypto';

  @override
  String get portfolioSelector => 'Portfölj';

  @override
  String get positionPriceChange => 'Kursförändring';

  @override
  String get priceChangeShort => 'Kurs';

  @override
  String get verifiedPositionGain => 'Verifierad vinst';

  @override
  String get portfolioTotalValue => 'Portföljvärde';

  @override
  String positionQuoteAsOf(String date) {
    return 'Kurs per $date';
  }

  @override
  String get positionCoverageExplanation =>
      'Uppgifter saknas för delar av den valda perioden. Vinst och avkastning beräknas endast för de datum som visas.';

  @override
  String valuationAsOf(String date) {
    return 'Per $date';
  }

  @override
  String get positionValuationHistory => 'Värderingskurser';

  @override
  String get budgetsSharedEnvelope => 'Delad budgetpost';

  @override
  String get portfolioCurrentValue => 'Aktuellt värde';

  @override
  String get portfolioPartialCash => 'Ofullständiga likvida medel';

  @override
  String get portfolioPartialValue => 'Ofullständiga uppgifter';

  @override
  String get chartDashes =>
      'Streckade linjer visar ofullständiga eller uppskattade värden. Ett avbrott betyder att användbara uppgifter saknas.';

  @override
  String chartMissingRecords(String account, String dates) {
    return '$account · Uppgifter saknas för $dates';
  }

  @override
  String chartLastRecord(String date) {
    return 'Senaste uppgift den $date';
  }

  @override
  String portfolioMixedDates(String first, String last) {
    return 'Uppgifter från $first till $last';
  }

  @override
  String get includeCash => 'Inkludera likvida medel';

  @override
  String cashAtClose(String date, String amount) {
    return 'Likvida medel den $date · $amount';
  }

  @override
  String get loadingFailed => 'Det gick inte att läsa in data';

  @override
  String get refreshFailed => 'Det gick inte att uppdatera';

  @override
  String get transactionSavedLocally =>
      'Sparad på den här enheten. Väntar på synkning.';

  @override
  String get calendarShortTitle => 'Kalender';

  @override
  String get calendarHistoryUnavailable => 'Historik saknas för perioden';

  @override
  String get calendarNetMovements => 'Nettorörelser';

  @override
  String get budgetsNoAvailableEnvelope => 'Utanför budget';

  @override
  String get budgetsLimitReached => 'Nådd';

  @override
  String get syncPending => 'Väntar på synkning';

  @override
  String get syncDeleting => 'Väntar på borttagning';

  @override
  String get syncFailed => 'Synkning misslyckades';

  @override
  String get performancePartialReturn => 'Endast avstämda dagar';

  @override
  String get activityYesterday => 'I går';

  @override
  String get performanceWeekShort => '7D';

  @override
  String get performanceYearShort => '1Å';

  @override
  String get performanceTotalInvested => 'Totalt investerat';

  @override
  String get positionFullHistoryGain => 'Resultat över tillgänglig historik';

  @override
  String positionWalletBreakdown(int count) {
    return 'Innehav ($count portföljer)';
  }

  @override
  String get positionAdvancedDetails => 'Avancerade uppgifter och affärer';

  @override
  String get performanceRangeToday => 'Idag';

  @override
  String get performanceRangeYtd => 'Sedan jan.';

  @override
  String get performanceMissingHoldingsHistory => 'Innehavshistorik saknas';

  @override
  String get performanceMissingPortfolioHistory =>
      'Ofullständig portföljhistorik';

  @override
  String get sessionReconnect => 'Logga in igen';

  @override
  String get providerAuthUnavailable =>
      'Inloggningsmetoder är inte tillgängliga';

  @override
  String get backendConfigPageReachable =>
      'Inloggningssidan är tillgänglig. Mobil-API:t kunde inte verifieras.';

  @override
  String settingsFlareStoreUpdate(String version) {
    return 'Uppdatera källan ForSure i FlareStore för att installera version $version.';
  }

  @override
  String get dataRefreshing => 'Uppdaterar…';

  @override
  String get dataFetchedNow => 'Hämtades nyss';

  @override
  String dataFetchedMinutes(int minutes) {
    return 'Hämtades för $minutes min sedan';
  }

  @override
  String dataFetchedAt(String time) {
    return 'Hämtades · $time';
  }

  @override
  String get positionValuationPrice => 'Kurs';

  @override
  String get positionClosingPrices => 'Stängningskurser';

  @override
  String get positionPriceLow => 'Periodens lägsta';

  @override
  String get positionPriceHigh => 'Periodens högsta';

  @override
  String get positionNoQuotes => 'Inga stängningskurser för perioden.';

  @override
  String get positionQuotesLoadFailed => 'Kunde inte läsa in stängningskurser';

  @override
  String get positionSecurityInfo => 'Värdepappersinformation';

  @override
  String get positionExchange => 'Börs';

  @override
  String get positionCountry => 'Land';

  @override
  String get positionWebsite => 'Webbplats';

  @override
  String get positionTradeFee => 'Courtage';

  @override
  String get positionPriceMonthShort => '1M';

  @override
  String get positionPriceQuarterShort => '3M';

  @override
  String get moreProjections => 'Prognoser & FIRE';

  @override
  String get moreProjectionsSubtitle => 'Ränta-på-ränta, FIRE & Monte Carlo';

  @override
  String get projectionsTitle => 'Prognoser & FIRE';

  @override
  String get projectionsTabCompound => 'Ränta-på-ränta';

  @override
  String get projectionsTabFire => 'FIRE';

  @override
  String get projectionsTabMonteCarlo => 'Monte Carlo';

  @override
  String get projectionsResetToLive => 'Återställ från Sure-data';

  @override
  String get projectionsResetApplied =>
      'Parametrar återställda från dina aktuella data.';

  @override
  String get projectionsScenarioBase => 'Bas';

  @override
  String get projectionsSaveScenario => 'Spara';

  @override
  String get projectionsSaveScenarioTitle => 'Spara scenario';

  @override
  String get projectionsScenarioNameLabel => 'Scenarionamn';

  @override
  String get projectionsScenarioNameHint => 't.ex. +300/mån, Nedgång';

  @override
  String get projectionsLoadingLiveData => 'Läser in kassaflöde…';

  @override
  String get projectionsPrefilledHint =>
      'Förifyllt · konton & 12 mån kassaflöde';

  @override
  String get projectionsBasisInvested => 'Investerat kapital';

  @override
  String get projectionsBasisNetWorth => 'Totalt netto';

  @override
  String projectionsProjectedIn(int year) {
    return 'Beräknad förmögenhet $year';
  }

  @override
  String get projectionsRealDollarsTag => 'Dagens köpkraft';

  @override
  String get projectionsNominalTag => 'Nominellt';

  @override
  String get projectionsAfterTax => 'Uppskattat efter skatt';

  @override
  String get projectionsTotalContributed => 'Totalt insatt';

  @override
  String get projectionsCompoundGains => 'Avkastning';

  @override
  String get projectionsMonthlyIncomeAtHorizon => 'Månadsinkomst (SWR)';

  @override
  String get projectionsEffectiveRate => 'Effektiv årsränta';

  @override
  String projectionsInflectionCallout(int year, int years) {
    return 'Brytpunkt $year (år $years): årlig avkastning överstiger ditt årliga sparande.';
  }

  @override
  String get projectionsPrincipal => 'Startkapital';

  @override
  String get projectionsContributions => 'Insättningar';

  @override
  String get projectionsGains => 'Avkastning';

  @override
  String get projectionsParameters => 'Parametrar';

  @override
  String get projectionsStartingCapital => 'Startkapital';

  @override
  String get projectionsContributionStart =>
      'Första insättningen (endast simulering)';

  @override
  String get projectionsContributionStartNow => 'Den här månaden';

  @override
  String get projectionsMonthlyContribution => 'Månadssparande';

  @override
  String get projectionsExpectedReturn => 'Förväntad årsavkastning';

  @override
  String get projectionsHorizon => 'Tidshorisont';

  @override
  String projectionsYearsCount(int years) {
    return '$years år';
  }

  @override
  String get projectionsAdjustInflation => 'Justera för inflation';

  @override
  String get projectionsAdjustInflationSubtitle =>
      'Visa framtida värde i dagens köpkraft';

  @override
  String get projectionsInflationRate => 'Förväntad inflation';

  @override
  String get projectionsTaxOnGains => 'Uppskattad vinstskatt';

  @override
  String get projectionsFireNumber => 'FIRE-mål';

  @override
  String projectionsFireProgress(String percent) {
    return '$percent uppnått';
  }

  @override
  String get projectionsCurrentPassiveIncome => 'Nuvarande passiv / mån';

  @override
  String get projectionsMonthlyExpenses => 'Månadsutgifter';

  @override
  String get projectionsFireMilestones => 'FIRE-milstolpar';

  @override
  String get projectionsLeanFire => 'Lean FIRE';

  @override
  String get projectionsLeanFireSubtitle => '75 % av nuvarande utgifter';

  @override
  String get projectionsCoastFire => 'Coast FIRE';

  @override
  String projectionsCoastFireSubtitle(int years) {
    return 'Sluta spara nu & nå FIRE om $years år';
  }

  @override
  String get projectionsFullFire => 'FIRE';

  @override
  String get projectionsFullFireSubtitle => '100 % av nuvarande utgifter';

  @override
  String get projectionsFatFire => 'Fat FIRE';

  @override
  String get projectionsFatFireSubtitle => '150 % av nuvarande utgifter';

  @override
  String get projectionsMilestoneReached => 'Uppnått';

  @override
  String get projectionsBeyondHorizon => '60+ år';

  @override
  String projectionsInYears(String years) {
    return 'Om $years år';
  }

  @override
  String get projectionsFireAssumptions => 'FIRE-antaganden';

  @override
  String get projectionsSafeWithdrawalRate => 'Säkert uttag (SWR)';

  @override
  String get projectionsCurrentAge => 'Nuvarande ålder (valfritt)';

  @override
  String get projectionsSetAge => 'Ange ålder';

  @override
  String projectionsAgeYears(int age) {
    return '$age år';
  }

  @override
  String get projectionsYearsUnit => 'år';

  @override
  String get projectionsFireProbability => 'Sannolikhet att nå FIRE';

  @override
  String projectionsSimulationsBadge(int count) {
    return '$count körningar';
  }

  @override
  String get projectionsPessimistic => 'Pessimistisk (P10)';

  @override
  String get projectionsMedian => 'Median (P50)';

  @override
  String get projectionsOptimistic => 'Optimistisk (P90)';

  @override
  String get projectionsRiskProfile => 'Risk & volatilitet';

  @override
  String get projectionsVolatility => 'Årlig volatilitet';

  @override
  String get projectionsProfileConservative => 'Försiktig (8 %)';

  @override
  String get projectionsProfileBalanced => 'Balanserad (12 %)';

  @override
  String get projectionsProfileEquities => 'Aktier (16 %)';

  @override
  String get projectionsProfileGrowthCrypto => 'Tillväxt + Krypto (25 %)';

  @override
  String projectionsMonteCarloNote(int count) {
    return 'Baserat på $count log-normala marknadsbanor med din avkastning och volatilitet.';
  }

  @override
  String get byType => 'Per typ';

  @override
  String get investmentsTools => 'Förmögenhetsverktyg';

  @override
  String get rebalanceShort => 'Smart DCA';

  @override
  String get rebalanceTitle => 'Smart DCA-ombalansering';

  @override
  String get rebalanceSubtitle =>
      'Simulera köp och försäljningar för att närma dig dina målvikter.';

  @override
  String get rebalanceContributionLabel => 'Belopp att investera';

  @override
  String get rebalanceBuyOnly => 'Endast köp';

  @override
  String get rebalanceFull => 'Köp och sälj';

  @override
  String rebalanceTargetShort(String target) {
    return 'mål $target';
  }

  @override
  String get concentrationTitle => 'Koncentration';

  @override
  String concentrationSingleAlert(String label, String weight) {
    return '$label utgör $weight av din portfölj.';
  }

  @override
  String concentrationTop3Alert(String weight) {
    return 'Topp 3 utgör $weight av din portfölj.';
  }

  @override
  String get moreFees => 'Avgiftsanalys';

  @override
  String get moreFeesSubtitle =>
      'Betalda avgifter, ETF-TER & ränta-på-ränta-effekt';

  @override
  String get feesTitle => 'Avgiftsanalys';

  @override
  String get feesTabReal => 'Betalda';

  @override
  String get feesTabOngoing => 'TER och avgifter';

  @override
  String get feesTabDrag => 'Påverkan';

  @override
  String get feesResetDefault => 'Återställ standard';

  @override
  String get feesTotalPaid => 'Totalt betalda avgifter';

  @override
  String get feesTradingFees => 'Courtage & handel';

  @override
  String get feesAccountBankFees => 'Konto- & bankavgifter';

  @override
  String get feesTradedVolume => 'Handlad volym';

  @override
  String get feesVolumeRatio => 'Avgift / volym';

  @override
  String get feesNoPaidFees => 'Inga avgifter registrerade för perioden.';

  @override
  String get feesByAccount => 'Per konto';

  @override
  String get feesBySecurity => 'Per värdepapper';

  @override
  String feesEventCount(int count) {
    return '$count avgift(er)';
  }

  @override
  String get feesWeightedRate => 'Viktad löpande avgift';

  @override
  String get feesEstimatedAnnualCost => 'Beräknad årskostnad';

  @override
  String get feesTerVsWrapper => 'TER + Konto';

  @override
  String feesHighFeeAlert(int count) {
    return '$count innehav eller konto med hög avgift (≥ 0,50 %/år).';
  }

  @override
  String get feesHoldingsTerHeader =>
      'TER per värdepapper (tryck för att ändra)';

  @override
  String get feesAccountsWrapperHeader =>
      'Årlig kontoavgift (tryck för att ändra)';

  @override
  String get feesSourceCustom => 'Anpassad';

  @override
  String get feesSourceAuto => 'Auto TER';

  @override
  String get feesSourceUnset => 'Ej angiven (0 %)';

  @override
  String feesDragHeadline(int years) {
    return 'Sammansatt avgiftskostnad på $years år';
  }

  @override
  String feesDragComparison(String current, String target) {
    return 'Nuvarande $current mot mål $target';
  }

  @override
  String feesExtraFireDelay(int months) {
    return 'Avgiftsskillnaden försenar ditt FIRE-mål med ca $months månad(er).';
  }

  @override
  String feesDragCurrentCurve(String rate) {
    return 'Nuvarande ($rate)';
  }

  @override
  String feesDragTargetCurve(String rate) {
    return 'Mål ($rate)';
  }

  @override
  String get feesDragLostLabel => 'Förlorat i avgifter';

  @override
  String get feesTargetFeeRate => 'Målavgift';

  @override
  String get scenarioSelector => 'Scenario';

  @override
  String get scenarioActive => 'Aktivt';

  @override
  String get scenarioDraft => 'Utkast';

  @override
  String get scenarioActions => 'Scenarioåtgärder';

  @override
  String get scenarioSaveCopy => 'Spara en kopia';

  @override
  String get scenarioMakeActive => 'Ange som aktivt';

  @override
  String get scenarioDiscardTitle => 'Vill du kasta utkastet?';

  @override
  String get scenarioDiscard => 'Kasta utkast';

  @override
  String get scenarioDeleteTitle => 'Vill du ta bort scenariot?';

  @override
  String get scenarioConflictHint =>
      'Scenariot ändrades på Sure. Kasta utkastet för att läsa in ändringen eller spara en kopia.';

  @override
  String scenarioFireComparison(String delta) {
    return 'Mot aktivt scenario · FIRE $delta år';
  }

  @override
  String scenarioAllocationComparison(String ticker, String delta) {
    return 'Mot aktivt scenario · $ticker $delta procentenheter';
  }

  @override
  String get filterGrouping => 'Gruppering';

  @override
  String get filterPeriod => 'Period';

  @override
  String get filterSort => 'Sortering';

  @override
  String get filterPortfolio => 'Portfölj';

  @override
  String get filterAccountType => 'Kontotyp';

  @override
  String get filterCurrency => 'Valuta';

  @override
  String get filterCategory => 'Kategori';

  @override
  String get scenarioDeactivate => 'Ta bort som aktivt scenario';

  @override
  String get filterLogLevel => 'Loggnivå';

  @override
  String get filterOtherPeriods => 'Andra perioder';

  @override
  String get filterFilters => 'Filter';

  @override
  String get performanceTodayShort => 'Dag';

  @override
  String get performanceYtdShort => 'I år';

  @override
  String recentTransactionsUncategorizedShortCount(int count) {
    return 'Okateg. · $count';
  }

  @override
  String get projectionsCapitalSource => 'Kapitalets källa';

  @override
  String get projectionsCapitalManual => 'Angivet belopp';

  @override
  String get investmentsPositionsShort => 'Innehav';

  @override
  String get investmentsAllocationShort => 'Förd.';

  @override
  String get investmentsPerformanceShort => 'Avkast.';
}
