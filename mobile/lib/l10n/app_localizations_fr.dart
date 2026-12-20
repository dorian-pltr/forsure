// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'ForSure';

  @override
  String get commonCancel => 'Annuler';

  @override
  String get commonSave => 'Enregistrer';

  @override
  String get commonTryAgain => 'Réessayer';

  @override
  String get commonDelete => 'Supprimer';

  @override
  String get commonAll => 'Tout';

  @override
  String get commonRefresh => 'Actualiser';

  @override
  String get commonClose => 'Fermer';

  @override
  String get commonUndo => 'Annuler';

  @override
  String get chatSuggestionNetWorth => 'Quel est mon patrimoine net actuel ?';

  @override
  String get chatSuggestionSpending =>
      'Comment mes dépenses ont-elles évolué ce mois-ci ?';

  @override
  String get chatSuggestionSavings => 'Comment améliorer mon taux d’épargne ?';

  @override
  String get chatSuggestionExpenses =>
      'Quels sont mes principaux postes de dépense récemment ?';

  @override
  String get performanceCachedData => 'Données en cache';

  @override
  String get loginFailed =>
      'Impossible de se connecter. Vérifie tes identifiants et réessaie.';

  @override
  String get loginCodeInvalid => 'Code d’authentification incorrect. Réessaie.';

  @override
  String get loginNetworkFailed =>
      'Serveur inaccessible. Vérifie la connexion et l’adresse du serveur.';

  @override
  String get loginServerResponseInvalid =>
      'Le serveur a renvoyé une réponse inattendue. Vérifie son adresse.';

  @override
  String get loginSsoFailed =>
      'La connexion avec le fournisseur d’identité a échoué. Réessaie.';

  @override
  String get backendConfigSaveUnavailable =>
      'Impossible d’enregistrer l’adresse. Réessaie.';

  @override
  String get loginEmailLabel => 'E-mail';

  @override
  String get loginEmailRequired => 'L’adresse e-mail est obligatoire';

  @override
  String get loginEmailInvalid => 'Saisis une adresse e-mail valide';

  @override
  String get loginPasswordLabel => 'Mot de passe';

  @override
  String get loginPasswordRequired => 'Le mot de passe est obligatoire';

  @override
  String get loginSignIn => 'Se connecter';

  @override
  String get loginSignInWithGoogle => 'Se connecter avec Google';

  @override
  String get loginMfaLabel => 'Code d’authentification';

  @override
  String get loginApiKeyLabel => 'Clé API';

  @override
  String get navHome => 'Accueil';

  @override
  String get quoteDate => 'Date du cours';

  @override
  String get navInvest => 'Investir';

  @override
  String get bySecurity => 'Par titre';

  @override
  String get byWallet => 'Par portefeuille';

  @override
  String get oneMonth => '1 mois';

  @override
  String get threeMonths => '3 mois';

  @override
  String get oneYear => '1 an';

  @override
  String get allTime => 'Tout';

  @override
  String get customDates => 'Dates libres';

  @override
  String get periodGain => 'Gain sur la période';

  @override
  String get netContributions => 'Apports nets';

  @override
  String get sortValue => 'Valeur';

  @override
  String get sortReturn => 'Rendement';

  @override
  String get sortWeight => 'Poids';

  @override
  String get positionValue => 'Valeur des positions';

  @override
  String get costBasis => 'Coût des unités détenues';

  @override
  String get unrealized => 'Plus-value latente';

  @override
  String get lastPrice => 'Dernier cours';

  @override
  String get periodTrades => 'Dernières opérations';

  @override
  String get brokerCash => 'Liquidités du compte';

  @override
  String get cryptoOnly => 'Crypto uniquement';

  @override
  String get returnCurve => 'Courbe du rendement (TWR)';

  @override
  String get coverageIncomplete =>
      'Historique incomplet ou flux non rapprochés';

  @override
  String get personalReturn => 'Rendement personnel annualisé (TRI)';

  @override
  String get annualReturns => 'Années civiles';

  @override
  String get providerSync => 'Synchronisations';

  @override
  String get lastSync => 'Dernière synchro réussie';

  @override
  String get lastSyncUnknown => 'Date de synchro inconnue';

  @override
  String get toReview => 'À vérifier';

  @override
  String get planned => 'Prévu';

  @override
  String get matched => 'Rapproché';

  @override
  String get recordedPaid => 'Déclaré payé';

  @override
  String get skippedBill => 'Ignoré';

  @override
  String get billsDue => 'Échéances récurrentes';

  @override
  String get noConnections => 'Aucune connexion signalée par le serveur';

  @override
  String get noBills => 'Aucune échéance enregistrée ce mois-ci';

  @override
  String get noLinkedPayment => 'Aucune écriture bancaire liée disponible';

  @override
  String get savingsReserve => 'Épargne';

  @override
  String get liquidAccounts => 'Liquidités';

  @override
  String get internalTransfer => 'Virement interne';

  @override
  String get investmentsTitle => 'Investissements';

  @override
  String get investmentsMenuSubtitle => 'Positions, répartition et rendement';

  @override
  String get investmentsPositions => 'Positions';

  @override
  String get investmentsAllocation => 'Répartition';

  @override
  String get investmentsPerformance => 'Performance';

  @override
  String get investmentsNoAccounts => 'Aucun compte de placement ou de crypto';

  @override
  String get investmentsNoPositions => 'Aucune position au dernier pointage';

  @override
  String get investmentsUnavailable => 'Données de placement indisponibles';

  @override
  String get investmentsSignIn =>
      'Reconnecte-toi pour charger les investissements.';

  @override
  String investmentsSnapshot(String date) {
    return 'Positions au $date';
  }

  @override
  String investmentsQuantity(String quantity) {
    return 'Quantité $quantity';
  }

  @override
  String investmentsCost(String cost) {
    return 'PRU $cost';
  }

  @override
  String get forSureSaveConflict =>
      'Ces réglages ont changé sur Sure. Vérifie les valeurs actualisées puis réessaie.';

  @override
  String get forSureSaveUnavailable =>
      'Enregistrement impossible. Connecte-toi à Sure puis réessaie.';

  @override
  String get investmentsTargets => 'Objectifs de répartition';

  @override
  String get investmentsTargetAllocation => 'Répartition cible';

  @override
  String get investmentsAddTicker => 'Ajouter un titre';

  @override
  String get investmentsTickerInvalid =>
      'Saisis un symbole unique de 32 caractères maximum.';

  @override
  String get investmentsWeightInvalid =>
      'Saisis un poids de 0 à 100 avec quatre décimales au maximum.';

  @override
  String get investmentsUseCurrentWeights => 'Reprendre les poids actuels';

  @override
  String investmentsTargetsTotal(String weight) {
    return '$weight sur 100 % répartis';
  }

  @override
  String investmentsTargetsRemaining(String weight) {
    return '$weight à répartir';
  }

  @override
  String investmentsTargetsOver(String weight) {
    return 'Retire $weight du total';
  }

  @override
  String get investmentsClearTargets => 'Effacer les cibles';

  @override
  String get investmentsInvalidTargets =>
      'Saisis jusqu’à 100 symboles uniques et des poids qui totalisent 100 %.';

  @override
  String get investmentsTargetSaveError =>
      'Échec de l’enregistrement des objectifs sur cet appareil.';

  @override
  String get investmentsTargetsUnavailable =>
      'La comparaison nécessite des positions complètes dans une même devise.';

  @override
  String get investmentsWeightBasis => 'Hors liquidités';

  @override
  String investmentsCashExcluded(String amount) {
    return 'Liquidités exclues · $amount';
  }

  @override
  String investmentsTargetComparison(String target, String gap) {
    return 'Cible $target · Écart $gap';
  }

  @override
  String get investmentsThisMonth => 'Ce mois-ci';

  @override
  String get investmentsYearToDate => 'Depuis janvier';

  @override
  String get investmentsMarketChange =>
      'Variation du marché hors versements et retraits';

  @override
  String get navTransactions => 'Transactions';

  @override
  String get navSettings => 'Réglages';

  @override
  String get navShowAmounts => 'Afficher les montants';

  @override
  String get navIntro => 'Présentation';

  @override
  String get navAssistant => 'Assistant';

  @override
  String get navMore => 'Plus';

  @override
  String get dashboardSyncError => 'Échec de la synchronisation';

  @override
  String get dashboardSyncFailed => 'La synchronisation a échoué. Réessaie.';

  @override
  String get dashboardRefreshing => 'Actualisation des comptes…';

  @override
  String get dashboardAccountsUpdated => 'Comptes actualisés';

  @override
  String get dashboardSyncing => 'Synchronisation avec le serveur…';

  @override
  String get dashboardSynced => 'Synchronisé';

  @override
  String get dashboardErrorLoadingAccounts =>
      'Impossible de charger les comptes';

  @override
  String get dashboardNoAccounts => 'Aucun compte pour le moment';

  @override
  String get dashboardNoAccountsSubtitle =>
      'Ajoute tes comptes dans l’application web pour les retrouver ici.';

  @override
  String get dashboardFilterEmpty =>
      'Aucun compte ne correspond au filtre sélectionné';

  @override
  String get chatListTitle => 'Discussions';

  @override
  String get chatListNewChat => 'Nouvelle discussion';

  @override
  String get chatListEmpty => 'Aucune discussion';

  @override
  String get chatListEmptySubtitle =>
      'Démarre une conversation avec ton assistant IA';

  @override
  String get chatListDeleteTitle => 'Supprimer la discussion';

  @override
  String get chatConversationNewTitle => 'Nouvelle conversation';

  @override
  String get chatConversationMessageHint =>
      'Pose une question sur tes finances…';

  @override
  String chatConversationGreetingWithName(String firstName) {
    return 'Bonjour $firstName, comment puis-je t’aider ?';
  }

  @override
  String get chatConversationGreetingNoName =>
      'Bonjour, comment puis-je t’aider ?';

  @override
  String get transactionFormNewTitle => 'Nouvelle opération';

  @override
  String get transactionFormTypeLabel => 'Type';

  @override
  String get transactionFormTypeExpense => 'Dépense';

  @override
  String get transactionFormTypeIncome => 'Revenu';

  @override
  String get transactionFormAmountLabel => 'Montant';

  @override
  String get transactionFormAmountRequired => 'Le montant est obligatoire';

  @override
  String get transactionFormAmountInvalid => 'Saisis un montant valide';

  @override
  String get transactionFormDateLabel => 'Date';

  @override
  String get transactionFormNameLabel => 'Libellé';

  @override
  String get transactionFormCategoryLabel => 'Catégorie';

  @override
  String get transactionEditTitle => 'Modifier l’opération';

  @override
  String get transactionEditNameLabel => 'Libellé';

  @override
  String get transactionEditNameRequired => 'Le libellé est obligatoire';

  @override
  String get transactionEditNotesLabel => 'Notes';

  @override
  String get transactionEditCategoryLabel => 'Catégorie';

  @override
  String get transactionEditMerchantLabel => 'Commerçant';

  @override
  String get transactionEditTagsLabel => 'Étiquettes';

  @override
  String get transactionEditSaving => 'Enregistrement…';

  @override
  String get transactionsListDeleteTitle => 'Supprimer l’opération';

  @override
  String transactionsListDeleteSingleContent(String name) {
    return 'Supprimer « $name » ?';
  }

  @override
  String get transactionsListDeleteMultiTitle => 'Supprimer les opérations';

  @override
  String get transactionsListDeleteMultiContent =>
      'Supprimer les opérations sélectionnées ?';

  @override
  String get transactionsListEmpty => 'Aucune opération';

  @override
  String get transactionsListAuthFailed =>
      'Authentification impossible. Reconnecte-toi.';

  @override
  String get transactionsListNoTransactionsYet =>
      'Aucune opération pour le moment';

  @override
  String get transactionsListEmptyAddFirst =>
      'Touche + pour ajouter ta première opération';

  @override
  String get transactionsListNoCategoryMatch =>
      'Aucune opération dans cette catégorie';

  @override
  String get transactionsListRetry => 'Réessayer';

  @override
  String get transactionsListDeletedSuccess => 'Opération supprimée';

  @override
  String get transactionsListSingleDeleteFailed =>
      'Impossible de supprimer l’opération';

  @override
  String transactionsListDeletedMulti(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count opérations supprimées',
      one: '$count opération supprimée',
    );
    return '$_temp0';
  }

  @override
  String get transactionsListDeleteFailed =>
      'Impossible de supprimer les opérations';

  @override
  String get transactionsListDeleteNoToken =>
      'Suppression impossible. Reconnecte-toi.';

  @override
  String get transactionsListUndoTitle => 'Annuler l’opération';

  @override
  String get transactionsListUndoRemovePending =>
      'Retirer cette opération en attente ?';

  @override
  String get transactionsListUndoRestoreConfirm => 'Rétablir cette opération ?';

  @override
  String get transactionsListUndoPendingRemoved =>
      'Opération en attente retirée';

  @override
  String get transactionsListUndoRestored => 'Opération rétablie';

  @override
  String get transactionsListUndoFailed => 'Impossible d’annuler l’opération';

  @override
  String get settingsSectionDisplay => 'Affichage';

  @override
  String get settingsSectionConnection => 'Connexion';

  @override
  String get settingsSectionDataManagement => 'Gestion des données';

  @override
  String get settingsSectionSecurity => 'Sécurité';

  @override
  String get settingsSectionDangerZone => 'Actions irréversibles';

  @override
  String get settingsThemeLabel => 'Thème';

  @override
  String get settingsThemeSystem => 'Système';

  @override
  String get settingsThemeLight => 'Clair';

  @override
  String get settingsThemeDark => 'Sombre';

  @override
  String get settingsProxyHeadersLabel => 'En-têtes de proxy personnalisés';

  @override
  String get settingsPrivacyHideAmountsLabel => 'Masquer les montants';

  @override
  String get settingsPrivacyHideAmountsContent =>
      'Masquer les montants dans toute l’application';

  @override
  String get settingsBiometricLabel => 'Verrouillage biométrique';

  @override
  String get settingsBiometricEnable => 'Activer le verrouillage biométrique ?';

  @override
  String get settingsBiometricEnableContent =>
      'Demander une authentification biométrique à la réouverture de l’application.';

  @override
  String get settingsCheckForUpdates => 'Rechercher des mises à jour';

  @override
  String get settingsUpdateAvailableTitle => 'Mise à jour disponible';

  @override
  String settingsUpdateAvailableContent(String version) {
    return 'La version $version est disponible. Mettre à jour ?';
  }

  @override
  String get settingsUpdateNewerVersionFallback => 'une version plus récente';

  @override
  String get settingsUpdateNow => 'Mettre à jour';

  @override
  String get settingsNoUpdateAvailable => 'Tu utilises la dernière version.';

  @override
  String get settingsUpdateError => 'Impossible de vérifier les mises à jour.';

  @override
  String get settingsClearDataTitle => 'Vider le cache';

  @override
  String get settingsClearDataContent =>
      'Les données téléchargées seront effacées de cet appareil. Les opérations en attente de synchronisation seront conservées.';

  @override
  String get settingsClearData => 'Effacer les données';

  @override
  String get settingsClearDataSuccess => 'Données locales effacées';

  @override
  String get settingsDeleteAccountTitle => 'Supprimer le compte';

  @override
  String get settingsDeleteAccount => 'Supprimer le compte';

  @override
  String get settingsSignOutTitle => 'Se déconnecter';

  @override
  String get settingsSignOutContent => 'Veux-tu te déconnecter ?';

  @override
  String get settingsSignOut => 'Se déconnecter';

  @override
  String get settingsDebugLogs => 'Journal de diagnostic';

  @override
  String get ssoOnboardingTitle => 'Associer ton compte';

  @override
  String get ssoOnboardingTabLink => 'Associer un compte existant';

  @override
  String get ssoOnboardingTabCreate => 'Créer un compte';

  @override
  String get ssoOnboardingFirstNameLabel => 'Prénom';

  @override
  String get ssoOnboardingLastNameLabel => 'Nom';

  @override
  String get ssoOnboardingLinkButton => 'Associer le compte';

  @override
  String get ssoOnboardingCreateButton => 'Créer un compte';

  @override
  String get ssoOnboardingAcceptInvitation => 'Accepter l’invitation';

  @override
  String get calendarTitle => 'Calendrier des comptes';

  @override
  String get calendarAccountTypeSection => 'Type de compte';

  @override
  String get calendarSegmentAssets => 'Actifs';

  @override
  String get calendarSegmentLiabilities => 'Dettes';

  @override
  String get calendarSelectAccount => 'Sélectionner un compte';

  @override
  String get calendarMonthlyChange => 'Variation mensuelle';

  @override
  String get calendarNoTransactions => 'Aucune opération ce jour-là';

  @override
  String get moreCalendar => 'Calendrier des comptes';

  @override
  String get moreCalendarSubtitle =>
      'Consulter les variations mensuelles par compte';

  @override
  String get moreRecentTransactions => 'Opérations récentes';

  @override
  String get moreRecentTransactionsSubtitle =>
      'Consulter les dernières opérations de tous les comptes';

  @override
  String get biometricTitle => 'Application verrouillée';

  @override
  String get biometricSubtitle => 'Authentifie-toi pour continuer';

  @override
  String get biometricUnlock => 'Déverrouiller';

  @override
  String get biometricAuthenticating => 'Authentification…';

  @override
  String get biometricLogOut => 'Se déconnecter';

  @override
  String get backendConfigTitle => 'Configuration';

  @override
  String get backendConfigSubtitle => 'Modifier l’adresse de ton serveur Sure';

  @override
  String get backendConfigExampleUrlsLabel => 'Exemples d’adresses';

  @override
  String get backendConfigUrlLabel => 'Adresse du serveur Sure';

  @override
  String get backendConfigUrlHint => 'https://app.sure.am';

  @override
  String get backendConfigProxyHeadersLabel =>
      'En-têtes de proxy personnalisés';

  @override
  String get backendConfigProxyHeadersSubtitle =>
      'En-têtes facultatifs pour un proxy inverse ou une passerelle d’authentification';

  @override
  String backendConfigProxyHeadersCount(int count) {
    return '$count en-tête(s) configuré(s)';
  }

  @override
  String get backendConfigTesting => 'Test en cours…';

  @override
  String get backendConfigTestButton => 'Tester la connexion';

  @override
  String get backendConfigContinueButton => 'Continuer';

  @override
  String get backendConfigChangeHint =>
      'Tu pourras modifier ce réglage plus tard.';

  @override
  String get recentTransactionsTitle => 'Opérations récentes';

  @override
  String get recentTransactionsEmpty => 'Aucune opération';

  @override
  String recentTransactionsUncategorizedCount(int count) {
    return 'Non catégorisées ($count)';
  }

  @override
  String get recentTransactionsNoUncategorized =>
      'Aucune opération non catégorisée';

  @override
  String get recentTransactionsDisplayLimit => 'Nombre de lignes';

  @override
  String recentTransactionsShowN(int count) {
    return 'Afficher $count lignes';
  }

  @override
  String get recentTransactionsPullToRefresh => 'Tirer pour actualiser';

  @override
  String get logViewerTitle => 'Journal de diagnostic';

  @override
  String get logViewerFilterAll => 'Tout';

  @override
  String get logViewerFilterInfo => 'Informations';

  @override
  String get logViewerFilterWarning => 'Avertissement';

  @override
  String get logViewerFilterError => 'Erreur';

  @override
  String get logViewerFilterDebug => 'Débogage';

  @override
  String get logViewerAutoScrollEnable => 'Activer le défilement automatique';

  @override
  String get logViewerAutoScrollDisable =>
      'Désactiver le défilement automatique';

  @override
  String get logViewerCopyLogs => 'Copier le journal';

  @override
  String get logViewerClearLogs => 'Effacer le journal';

  @override
  String get logViewerLogsCopied => 'Journal copié';

  @override
  String get logViewerEmpty => 'Aucune entrée';

  @override
  String get connectivityOffline => 'Tu es hors ligne';

  @override
  String connectivityPendingSync(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count opérations à synchroniser',
      one: '$count opération à synchroniser',
    );
    return '$_temp0';
  }

  @override
  String get connectivitySyncNow => 'Synchroniser';

  @override
  String get proxyHeadersAddHeader => 'Ajouter un en-tête';

  @override
  String get proxyHeadersNameLabel => 'Nom de l’en-tête';

  @override
  String get proxyHeadersNameHint => 'X-Auth-Token';

  @override
  String get proxyHeadersValueLabel => 'Valeur de l’en-tête';

  @override
  String get proxyHeadersRemove => 'Retirer l’en-tête';

  @override
  String get accountDetailRefreshTooltip => 'Actualiser les détails du compte';

  @override
  String get accountDetailRecentBalanceHistory => 'Solde sur 7 jours';

  @override
  String get accountDetailSavings => 'Compte d’épargne';

  @override
  String get accountDetailChecking => 'Compte courant';

  @override
  String get accountDetailDraft => 'Brouillon';

  @override
  String get accountDetailDisabled => 'Désactivé';

  @override
  String get accountDetailTopHoldings => 'Principales positions';

  @override
  String get accountDetailHoldingFallback => 'Position';

  @override
  String accountDetailCashChip(String amount) {
    return 'Liquidités $amount';
  }

  @override
  String get biometricLockFailedRetry =>
      'Échec de l’authentification. Touche Déverrouiller pour réessayer.';

  @override
  String get settingsBiometricVerifyReason =>
      'Confirme ton identité pour activer le verrouillage';

  @override
  String get settingsBiometricFailed =>
      'Échec de l’authentification biométrique.';

  @override
  String get settingsUpdateOpenStoreError =>
      'Impossible d’ouvrir le lien vers la boutique';

  @override
  String get settingsClearDataFailed =>
      'Impossible d’effacer les données locales.';

  @override
  String get settingsClearDataSuccessDetailed =>
      'Données locales effacées. Tire pour synchroniser avec le serveur.';

  @override
  String get settingsContactOpenLinkError => 'Impossible d’ouvrir le lien';

  @override
  String get settingsResetAccountContent =>
      'La réinitialisation supprimera tes comptes financiers, catégories, commerçants, étiquettes et autres données. Ton compte utilisateur sera conservé. Cette action est irréversible. Continuer ?';

  @override
  String get settingsResetAccount => 'Réinitialiser le compte';

  @override
  String get settingsResetAccountInitiated =>
      'Réinitialisation en cours. Cela peut prendre un moment.';

  @override
  String get settingsResetAccountFailed =>
      'Impossible de réinitialiser le compte';

  @override
  String get settingsDeleteAccountConfirmContent =>
      'La suppression de ton compte effacera définitivement toutes tes données. Veux-tu supprimer ton compte ?';

  @override
  String get settingsDeleteAccountFailed => 'Impossible de supprimer le compte';

  @override
  String get settingsProxyHeadersNote =>
      'L’application envoie ces en-têtes avec ses requêtes API. Les pages de connexion unique ouvertes dans un navigateur externe peuvent ne pas les recevoir.';

  @override
  String get settingsProxyHeadersSaved => 'En-têtes de proxy enregistrés';

  @override
  String get settingsProxyHeadersSaveFailed =>
      'Impossible d’enregistrer les en-têtes de proxy.';

  @override
  String settingsAppVersion(String version) {
    return 'Version de l’application · $version';
  }

  @override
  String get settingsCheckForUpdatesSubtitle =>
      'Vérifier si une nouvelle version est disponible';

  @override
  String get settingsContactUs => 'Nous contacter';

  @override
  String get settingsDebugLogsSemantics => 'Ouvrir le journal de diagnostic';

  @override
  String get settingsDebugLogsSubtitle =>
      'Consulter le journal de l’application';

  @override
  String get settingsGroupByAccountType => 'Regrouper par type de compte';

  @override
  String get settingsGroupByAccountTypeSubtitle =>
      'Regrouper les comptes par type (banque, crypto…)';

  @override
  String get settingsProxyHeadersTileTitle => 'En-têtes de proxy personnalisés';

  @override
  String get settingsProxyHeadersTileSubtitleEmpty =>
      'En-têtes facultatifs pour un proxy inverse ou une passerelle d’authentification';

  @override
  String settingsProxyHeadersTileSubtitleCount(int count) {
    return '$count en-tête(s) configuré(s)';
  }

  @override
  String get settingsClearDataTileSubtitle =>
      'Effacer les opérations et les comptes téléchargés';

  @override
  String get settingsResetAccountTileSubtitle =>
      'Supprimer les comptes financiers, catégories, commerçants et étiquettes en conservant le compte utilisateur';

  @override
  String get settingsDeleteAccountTileSubtitle =>
      'Supprimer définitivement toutes les données. Cette action est irréversible.';

  @override
  String get settingsUserFallback => 'Utilisateur';

  @override
  String chatListDeleteMultiContent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Supprimer $count discussions ? Cette action est irréversible.',
      one: 'Supprimer $count discussion ? Cette action est irréversible.',
    );
    return '$_temp0';
  }

  @override
  String get chatListDeletedSuccess => 'Discussions supprimées';

  @override
  String get chatListDeleteFailed => 'Impossible de supprimer les discussions';

  @override
  String get chatListIncomplete =>
      'Le chargement est incomplet. Certaines discussions peuvent manquer.';

  @override
  String get chatListError => 'Impossible de charger les discussions';

  @override
  String get chatListJustNow => 'À l’instant';

  @override
  String chatListDeleteSingleContent(String title) {
    return 'Supprimer « $title » ?';
  }

  @override
  String get loginSignUpOpenError =>
      'Impossible d’ouvrir la page d’inscription';

  @override
  String get loginApiKeyDialogTitle => 'Connexion par clé API';

  @override
  String get loginApiKeyDialogBody => 'Saisis ta clé API pour te connecter.';

  @override
  String get loginApiKeyInvalid => 'Clé API invalide';

  @override
  String get loginApiKeySignIn => 'Se connecter';

  @override
  String get loginDemoOrSignUpPrefix => 'Compte de démonstration ou ';

  @override
  String get loginSignUpLink => 'S’inscrire';

  @override
  String get loginSignUpSuffix => ' !';

  @override
  String get loginMfaInfo =>
      'L’authentification à deux facteurs est activée. Saisis ton code.';

  @override
  String get loginMfaCodeRequired => 'Saisis ton code d’authentification';

  @override
  String get loginOrDivider => 'ou';

  @override
  String get loginServerUrlHeading => 'Adresse du serveur Sure';

  @override
  String get loginApiKeyLoginButton => 'Connexion par clé API';

  @override
  String get loginBackendSettingsTooltip => 'Réglages du serveur';

  @override
  String get transactionEditSessionExpired =>
      'Session expirée. Reconnecte-toi.';

  @override
  String get transactionEditUpdated => 'Opération modifiée';

  @override
  String get transactionEditUpdateFailed =>
      'Impossible de modifier l’opération';

  @override
  String transactionEditNameMaxLength(int max) {
    return 'Le libellé est limité à $max caractères';
  }

  @override
  String get transactionEditNameInvalidChars =>
      'Le libellé contient des caractères non pris en charge';

  @override
  String transactionEditNotesMaxLength(int max) {
    return 'Les notes sont limitées à $max caractères';
  }

  @override
  String get transactionEditNotesInvalidChars =>
      'Les notes contiennent des caractères non pris en charge';

  @override
  String get transactionEditNoCategory => 'Sans catégorie';

  @override
  String get transactionEditCurrentCategory => 'Catégorie actuelle';

  @override
  String get transactionEditNoMerchant => 'Sans commerçant';

  @override
  String get transactionEditCurrentMerchant => 'Commerçant actuel';

  @override
  String get transactionEditNoTags => 'Aucune étiquette disponible';

  @override
  String get transactionEditUnknownTag => 'Étiquette inconnue';

  @override
  String get transactionEditSyncedOnly =>
      'Seules les opérations synchronisées sont modifiables sur mobile.';

  @override
  String get transactionEditCategoryHelper => 'Choisir une autre catégorie';

  @override
  String get transactionEditMerchantHelper => 'Choisir un autre commerçant';

  @override
  String get transactionFormSessionExpired =>
      'Session expirée. Reconnecte-toi.';

  @override
  String get transactionFormAmountRequiredPrompt => 'Saisis un montant';

  @override
  String get transactionFormAmountInvalidNumber => 'Saisis un nombre valide';

  @override
  String get transactionFormAmountTooSmall =>
      'Le montant doit être supérieur à zéro';

  @override
  String get transactionFormCreateSuccessOnline => 'Opération créée';

  @override
  String get transactionFormCreateSuccessOffline =>
      'Opération enregistrée. Elle sera synchronisée à la reconnexion.';

  @override
  String get transactionFormCreateFailed => 'Impossible de créer l’opération';

  @override
  String transactionFormGenericError(String error) {
    return 'Erreur · $error';
  }

  @override
  String get transactionFormLess => 'Moins';

  @override
  String get transactionFormMore => 'Plus';

  @override
  String get transactionFormDateHelper => 'Facultatif (aujourd’hui par défaut)';

  @override
  String get transactionFormNameHelper => 'Facultatif (SureApp par défaut)';

  @override
  String get transactionFormCategoryLoading => 'Chargement des catégories…';

  @override
  String get transactionFormCategoryHelper => 'Facultatif';

  @override
  String get transactionFormNoCategory => 'Sans catégorie';

  @override
  String get transactionFormCreateButton => 'Créer l’opération';

  @override
  String get transactionFormAmountHelper => 'Obligatoire';

  @override
  String get logViewerClearConfirm => 'Effacer tout le journal ?';

  @override
  String get logViewerClear => 'Effacer';

  @override
  String get chatConversationEditTitle => 'Modifier le titre';

  @override
  String get chatConversationTitleLabel => 'Titre de la discussion';

  @override
  String get chatConversationRefreshTooltip => 'Actualiser';

  @override
  String get chatConversationLoadError => 'Impossible de charger la discussion';

  @override
  String get navEnableAiChatTitle => 'Activer l’assistant IA ?';

  @override
  String get navEnableAiChatContent =>
      'L’assistant IA est désactivé dans les réglages du compte. Veux-tu l’activer ?';

  @override
  String get navEnableAiChatNotNow => 'Plus tard';

  @override
  String get navEnableAiChatConfirm => 'Activer l’IA';

  @override
  String get navEnableAiChatFailed =>
      'Impossible d’activer l’IA pour le moment.';

  @override
  String get transactionsListEditTooltip => 'Modifier l’opération';

  @override
  String get connectivitySignInToSync =>
      'Connecte-toi pour synchroniser les opérations';

  @override
  String get connectivitySyncSuccess => 'Opérations synchronisées';

  @override
  String get connectivitySyncFailed =>
      'Échec de la synchronisation des opérations. Réessaie.';

  @override
  String get connectivityAuthFailed => 'Authentification impossible. Réessaie.';

  @override
  String ssoOnboardingSignedInAs(String email) {
    return 'Connexion avec $email';
  }

  @override
  String get ssoOnboardingGoogleVerified => 'Compte Google vérifié';

  @override
  String get ssoOnboardingLinkCredentialsNote =>
      'Saisis tes identifiants pour associer ton compte à Google.';

  @override
  String get ssoOnboardingPendingInvitationNote =>
      'Une invitation t’attend. Accepte-la pour rejoindre un foyer existant.';

  @override
  String get ssoOnboardingCreateIdentityNote =>
      'Créer un compte avec ton identité Google.';

  @override
  String get ssoOnboardingFirstNameRequired => 'Le prénom est obligatoire';

  @override
  String get ssoOnboardingLastNameRequired => 'Le nom est obligatoire';

  @override
  String get backendConfigTimeout =>
      'Délai de connexion dépassé. Vérifie l’adresse et réessaie.';

  @override
  String get backendConfigSuccess => 'Connexion établie';

  @override
  String backendConfigServerError(int code) {
    return 'Le serveur a répondu avec le code $code. Vérifie que cette adresse correspond à un serveur Sure.';
  }

  @override
  String backendConfigConnectionFailed(String error) {
    return 'Échec de la connexion · $error';
  }

  @override
  String backendConfigSaveFailed(String error) {
    return 'Impossible d’enregistrer l’adresse · $error';
  }

  @override
  String get backendConfigUrlRequired => 'Saisis l’adresse du serveur';

  @override
  String get backendConfigUrlScheme =>
      'L’adresse doit commencer par http:// ou https://';

  @override
  String get backendConfigUrlInvalid => 'Saisis une adresse valide';

  @override
  String get backendConfigHeadersHelp =>
      'L’application envoie ces en-têtes avec ses requêtes API. Les pages de connexion unique ouvertes dans un navigateur externe peuvent ne pas les recevoir.';

  @override
  String get recentTransactionsUnknownAccount => 'Compte inconnu';

  @override
  String get accountDetailUnavailable =>
      'Détails du compte temporairement indisponibles';

  @override
  String chatListMinutesAgo(int minutes) {
    return 'Il y a $minutes min';
  }

  @override
  String chatListHoursAgo(int hours) {
    return 'Il y a $hours h';
  }

  @override
  String chatListDaysAgo(int days) {
    return 'Il y a $days j';
  }

  @override
  String get chatConversationStartFailed =>
      'Impossible de démarrer la conversation. Réessaie.';

  @override
  String get moreBudgets => 'Budgets';

  @override
  String get moreBudgetsSubtitle =>
      'Prévisions et dépenses réelles par catégorie';

  @override
  String get budgetsTitle => 'Budget';

  @override
  String get budgetsPreviousMonth => 'Mois précédent';

  @override
  String get budgetsNextMonth => 'Mois suivant';

  @override
  String get budgetsBudgeted => 'Prévu';

  @override
  String get budgetsActual => 'Réel';

  @override
  String get budgetsRemaining => 'Disponible';

  @override
  String get budgetsIncome => 'Revenus';

  @override
  String budgetsExpectedIncome(String amount) {
    return 'Prévision de $amount';
  }

  @override
  String budgetsOfAmount(String amount) {
    return 'sur $amount';
  }

  @override
  String budgetsAmountLeft(String amount) {
    return '$amount disponibles';
  }

  @override
  String budgetsOverBy(String amount) {
    return 'Dépassement de $amount';
  }

  @override
  String budgetsRolledOver(String amount) {
    return 'Report de +$amount';
  }

  @override
  String get budgetsNoLimit => 'Aucun budget';

  @override
  String get budgetsCategoriesTitle => 'Catégories';

  @override
  String budgetsFilterOverBudget(int count) {
    return 'Dépassements ($count)';
  }

  @override
  String get budgetsOverBudget => 'Budget dépassé';

  @override
  String get budgetsNearLimit => 'Limite proche';

  @override
  String budgetsBudgetNumber(int number) {
    return 'Budget $number';
  }

  @override
  String budgetsNoBudgetTitle(String month) {
    return 'Aucun budget pour $month';
  }

  @override
  String get budgetsNoBudgetMessage =>
      'Les budgets se créent dans la version web de Sure. Ouvre la rubrique Budgets pour préparer ce mois.';

  @override
  String get budgetsNotSetUpMessage =>
      'Aucun plafond de dépenses pour ce mois. Tu peux en définir dans la version web de Sure.';

  @override
  String get budgetsNoCategories =>
      'Aucune catégorie budgétée ni dépense ce mois-ci.';

  @override
  String get budgetsOfflineTitle => 'Tu es hors ligne';

  @override
  String get budgetsOfflineMessage =>
      'Connecte-toi pour charger le budget du mois.';

  @override
  String get budgetsOfflineCached =>
      'Hors ligne. Les derniers chiffres chargés sont affichés.';

  @override
  String get budgetsRefreshFailed =>
      'Actualisation impossible. Les derniers chiffres chargés sont affichés.';

  @override
  String get budgetsLoadFailed => 'Impossible de charger les budgets';

  @override
  String get budgetsSessionExpired => 'Ta session a expiré. Reconnecte-toi.';

  @override
  String budgetCategoryTransactionsEmpty(String month) {
    return 'Aucune opération dans cette catégorie pour $month.';
  }

  @override
  String get budgetCategoryTransactionsLoadMore => 'Charger la suite';

  @override
  String get budgetCategoryTransactionsLoadFailed =>
      'Impossible de charger les opérations';

  @override
  String get moreCashFlow => 'Flux de trésorerie';

  @override
  String get moreCashFlowSubtitle =>
      'Revenus, dépenses et épargne par catégorie';

  @override
  String get cashFlowTitle => 'Flux de trésorerie';

  @override
  String get cashFlowPeriodCurrentMonth => 'Ce mois-ci';

  @override
  String get cashFlowPeriodLastMonth => 'Mois dernier';

  @override
  String get cashFlowPeriodLast30Days => '30 derniers jours';

  @override
  String get cashFlowPeriodLast90Days => '90 derniers jours';

  @override
  String get cashFlowPeriodCurrentYear => 'Depuis janvier';

  @override
  String get cashFlowPeriodLast365Days => '365 derniers jours';

  @override
  String get cashFlowIncome => 'Revenus';

  @override
  String get cashFlowExpenses => 'Dépenses';

  @override
  String get cashFlowNetSavings => 'Épargne nette';

  @override
  String cashFlowSavingsRate(String rate) {
    return 'Taux d’épargne de $rate';
  }

  @override
  String get cashFlowExpensesByCategory => 'Dépenses par catégorie';

  @override
  String get cashFlowIncomeByCategory => 'Revenus par catégorie';

  @override
  String cashFlowShareOfExpenses(String percent) {
    return '$percent des dépenses';
  }

  @override
  String cashFlowShareOfIncome(String percent) {
    return '$percent des revenus';
  }

  @override
  String get cashFlowEmpty => 'Aucun revenu ni dépense sur la période';

  @override
  String get cashFlowEmptySubtitle =>
      'Choisis une autre période ou tire pour actualiser.';

  @override
  String get cashFlowNoExpenses => 'Aucune dépense sur la période';

  @override
  String get cashFlowNoIncome => 'Aucun revenu sur la période';

  @override
  String get cashFlowLoadFailed =>
      'Impossible de charger les flux de trésorerie';

  @override
  String get cashFlowOffline =>
      'Tu es hors ligne. Une connexion au serveur Sure est nécessaire pour calculer les flux.';

  @override
  String get cashFlowOutdated => 'Données anciennes';

  @override
  String get cashFlowTransactionsEmpty => 'Aucune opération sur la période';

  @override
  String get cashFlowTransactionsLoadFailed =>
      'Impossible de charger les opérations';

  @override
  String get splitBadge => 'Ventilée';

  @override
  String get splitSectionTitle => 'Ventilation';

  @override
  String get splitSectionDescription =>
      'Cette opération est répartie entre les lignes suivantes.';

  @override
  String get splitChildTitle => 'Ligne de ventilation';

  @override
  String get splitChildDescription =>
      'Cette ligne appartient à une opération ventilée. Modifie la ventilation pour la changer.';

  @override
  String get splitChildEditLocked =>
      'Utilise « Modifier la ventilation » pour modifier ces lignes.';

  @override
  String get splitStatusUnknownLocked =>
      'Vérification de la ventilation en cours. Les champs seront disponibles après vérification.';

  @override
  String get splitUncategorized => '(sans catégorie)';

  @override
  String get splitTransactionButton => 'Ventiler l’opération';

  @override
  String get splitTransactionDescription =>
      'Répartir cette opération entre plusieurs catégories et montants.';

  @override
  String get splitEditButton => 'Modifier la ventilation';

  @override
  String get splitUnsplitButton => 'Annuler la ventilation';

  @override
  String get splitUnsplitTitle => 'Annuler la ventilation de l’opération';

  @override
  String get splitUnsplitConfirm =>
      'Toutes les lignes seront retirées et l’opération d’origine sera rétablie.';

  @override
  String get splitUnsplitSuccess => 'Ventilation annulée';

  @override
  String get splitUnsplitFailed => 'Impossible d’annuler la ventilation';

  @override
  String get splitOfflineNotice =>
      'Connecte-toi pour charger ou modifier la ventilation.';

  @override
  String get splitLoadFailed => 'Impossible de charger la ventilation.';

  @override
  String get splitEditorNewTitle => 'Ventiler l’opération';

  @override
  String get splitEditorEditTitle => 'Modifier la ventilation';

  @override
  String get splitEditorOriginalAmount => 'Montant initial';

  @override
  String splitEditorRowLabel(int number) {
    return 'Ligne $number';
  }

  @override
  String get splitEditorNameLabel => 'Libellé';

  @override
  String get splitEditorNamePlaceholder => 'Libellé de la ligne';

  @override
  String get splitEditorNameRequired => 'Le libellé est obligatoire';

  @override
  String get splitEditorAmountLabel => 'Montant';

  @override
  String get splitEditorAmountHelper =>
      'Utilise le même signe que le montant initial. Un signe moins indique un mouvement de sens inverse.';

  @override
  String get splitEditorAmountRequired => 'Le montant est obligatoire';

  @override
  String get splitEditorAmountInvalid => 'Saisis un montant valide';

  @override
  String get splitEditorAmountZero => 'Le montant doit être différent de zéro';

  @override
  String splitEditorAmountTooPrecise(int decimals) {
    return 'Utilise au maximum $decimals décimales';
  }

  @override
  String get splitEditorCategoryLabel => 'Catégorie';

  @override
  String get splitEditorAddRow => 'Ajouter une ligne';

  @override
  String get splitEditorRemoveRow => 'Retirer la ligne';

  @override
  String get splitEditorRemaining => 'Reste à répartir';

  @override
  String get splitEditorAmountsMustMatch =>
      'Le total des lignes doit correspondre au montant initial.';

  @override
  String get splitEditorSubmitNew => 'Ventiler l’opération';

  @override
  String get splitEditorSubmitEdit => 'Enregistrer la ventilation';

  @override
  String get splitEditorSaved => 'Opération ventilée';

  @override
  String get splitEditorUpdated => 'Ventilation enregistrée';

  @override
  String get splitEditorSaveFailed => 'Impossible d’enregistrer la ventilation';

  @override
  String get splitEditorOffline =>
      'Tu es hors ligne. Reconnecte-toi pour enregistrer la ventilation.';

  @override
  String get transactionsListSplitDeleteBlocked =>
      'Annule la ventilation avant de supprimer cette opération.';

  @override
  String get transactionsListSplitStatusUnknown =>
      'Impossible de vérifier la ventilation. Réessaie.';

  @override
  String get netWorthTitle => 'Patrimoine net';

  @override
  String get navActivity => 'Activité';

  @override
  String get chartMarketValue => 'Valeur de marché';

  @override
  String get chartNetCapital => 'Capital net';

  @override
  String get chartReturn => 'Rendement';

  @override
  String get chartEstimate => 'Estimé';

  @override
  String get chartTotal => 'Total';

  @override
  String get returnUnavailable => 'Performance indisponible';

  @override
  String get bankAccountType => 'Compte bancaire';

  @override
  String get creditCardType => 'Carte de crédit';

  @override
  String get investmentType => 'Placement';

  @override
  String get loanType => 'Emprunt';

  @override
  String get propertyType => 'Immobilier';

  @override
  String get vehicleType => 'Véhicule';

  @override
  String get otherAssetType => 'Autre actif';

  @override
  String get otherLiabilityType => 'Autre passif';

  @override
  String get positionUnitCost => 'PRU';

  @override
  String get positionUnits => 'Quantité';

  @override
  String get positionSnapshotDate => 'Date de position';

  @override
  String get positionAcquisition => 'Acquisition';

  @override
  String get introTitle => 'Premiers pas';

  @override
  String get introPending =>
      'Le parcours de découverte sera bientôt disponible.';

  @override
  String get introAssistant => 'Ouvrir l’assistant';

  @override
  String get activityUnavailable => 'Impossible de charger ces informations.';

  @override
  String get performanceValue => 'Valeur';

  @override
  String get performanceScope => 'Tous les portefeuilles';

  @override
  String get performancePortfolios => 'Portefeuilles';

  @override
  String get performanceAccounts => 'Comptes';

  @override
  String get performanceWithCash => 'Avec liquidités';

  @override
  String performanceCoverage(int count, int total) {
    return 'Historique · $count/$total j';
  }

  @override
  String performanceLastVerified(String date) {
    return 'Rendement vérifié jusqu’au $date';
  }

  @override
  String get performanceHistoryDetails => 'Détail du calcul';

  @override
  String get chartWalletsAll => 'Tous';

  @override
  String get chartZeroExplain =>
      'Aucune nouvelle opération connue. Le calcul conserve ce solde en attendant le prochain relevé.';

  @override
  String chartConfirmedDays(int count) {
    return '$count j complets';
  }

  @override
  String chartZeroDays(int count) {
    return '$count j avec report';
  }

  @override
  String chartUncertainDays(int count) {
    return '$count j incomplets';
  }

  @override
  String get chartKey => 'Lecture de la courbe';

  @override
  String get chartSolid => 'Relevé complet ou solde nul reconduit';

  @override
  String get chartDashLabel => 'Valeur partielle ou estimée';

  @override
  String chartReturnGuide(String date) {
    return 'Les pointillés horizontaux prolongent le dernier rendement connu au $date. Les jours suivants sont exclus du calcul.';
  }

  @override
  String get chartGap => 'Calcul impossible ce jour-là';

  @override
  String get performanceObservedAccounts =>
      'Chaque portefeuille est inclus à partir de son premier historique disponible.';

  @override
  String get performanceOnlyDay => '1 jour vérifié';

  @override
  String get performanceInRange => 'Gain observé';

  @override
  String performanceOpening(String date) {
    return 'À l’ouverture du $date';
  }

  @override
  String performanceCheckAccount(String account, String date) {
    return '$account · Mouvements à vérifier le $date';
  }

  @override
  String get loadingState => 'Chargement';

  @override
  String get cryptoAccountType => 'Crypto';

  @override
  String get portfolioSelector => 'Portefeuille';

  @override
  String get positionPriceChange => 'Variation du cours';

  @override
  String get priceChangeShort => 'Marché';

  @override
  String get verifiedPositionGain => 'Gain vérifié';

  @override
  String get portfolioTotalValue => 'Valeur du portefeuille';

  @override
  String positionQuoteAsOf(String date) {
    return 'Cours au $date';
  }

  @override
  String get positionCoverageExplanation =>
      'Les données ne couvrent pas toute la période choisie. Le gain et le rendement sont calculés uniquement sur les dates affichées.';

  @override
  String valuationAsOf(String date) {
    return 'Au $date';
  }

  @override
  String get positionValuationHistory => 'Cours de valorisation';

  @override
  String get budgetsSharedEnvelope => 'Enveloppe partagée';

  @override
  String get portfolioCurrentValue => 'Valeur actuelle';

  @override
  String get portfolioPartialCash => 'Liquidités partielles';

  @override
  String get portfolioPartialValue => 'Données partielles';

  @override
  String get chartDashes =>
      'Les pointillés indiquent une valeur incomplète ou estimée. Une interruption indique une absence de données exploitables.';

  @override
  String chartMissingRecords(String account, String dates) {
    return '$account · Relevé manquant · $dates';
  }

  @override
  String chartLastRecord(String date) {
    return 'Dernier relevé le $date';
  }

  @override
  String portfolioMixedDates(String first, String last) {
    return 'Données du $first au $last';
  }

  @override
  String get includeCash => 'Inclure les liquidités';

  @override
  String cashAtClose(String date, String amount) {
    return 'Dont liquidités au $date · $amount';
  }

  @override
  String get loadingFailed => 'Chargement impossible';

  @override
  String get refreshFailed => 'Actualisation impossible';

  @override
  String get transactionSavedLocally =>
      'Enregistrée sur cet appareil. En attente de synchronisation.';

  @override
  String get calendarShortTitle => 'Calendrier';

  @override
  String get calendarHistoryUnavailable =>
      'Historique indisponible sur cette période';

  @override
  String get calendarNetMovements => 'Mouvements nets';

  @override
  String get budgetsNoAvailableEnvelope => 'Hors budget';

  @override
  String get budgetsLimitReached => 'Atteint';

  @override
  String get syncPending => 'En attente de synchronisation';

  @override
  String get syncDeleting => 'Suppression en attente';

  @override
  String get syncFailed => 'Échec de synchronisation';

  @override
  String get performancePartialReturn => 'Jours rapprochés uniquement';

  @override
  String get activityYesterday => 'Hier';

  @override
  String get performanceWeekShort => '7J';

  @override
  String get performanceYearShort => '1A';

  @override
  String get performanceTotalInvested => 'Total investi';

  @override
  String get positionFullHistoryGain => 'Gain sur l’historique disponible';

  @override
  String positionWalletBreakdown(int count) {
    return 'Répartition ($count portefeuilles)';
  }

  @override
  String get positionAdvancedDetails => 'Détails avancés & opérations';

  @override
  String get performanceRangeToday => 'Aujourd’hui';

  @override
  String get performanceRangeYtd => 'Depuis janv.';

  @override
  String get performanceMissingHoldingsHistory =>
      'Historique des positions indisponible';

  @override
  String get performanceMissingPortfolioHistory =>
      'Historique du portefeuille incomplet';

  @override
  String get sessionReconnect => 'Se reconnecter';

  @override
  String get providerAuthUnavailable => 'Modes de connexion indisponibles';

  @override
  String get backendConfigPageReachable =>
      'Page de connexion accessible. API mobile non vérifiée.';

  @override
  String settingsFlareStoreUpdate(String version) {
    return 'Rafraîchis la source ForSure dans FlareStore pour installer la version $version.';
  }

  @override
  String get dataRefreshing => 'Actualisation…';

  @override
  String get dataFetchedNow => 'Récupéré à l’instant';

  @override
  String dataFetchedMinutes(int minutes) {
    return 'Récupéré il y a $minutes min';
  }

  @override
  String dataFetchedAt(String time) {
    return 'Récupéré · $time';
  }

  @override
  String get positionValuationPrice => 'Cours retenu';

  @override
  String get positionClosingPrices => 'Cours de clôture';

  @override
  String get positionPriceLow => 'Plus bas de la période';

  @override
  String get positionPriceHigh => 'Plus haut de la période';

  @override
  String get positionNoQuotes =>
      'Aucun cours de clôture disponible sur cette période.';

  @override
  String get positionQuotesLoadFailed => 'Chargement des cours impossible';

  @override
  String get positionSecurityInfo => 'Informations du titre';

  @override
  String get positionExchange => 'Place de cotation';

  @override
  String get positionCountry => 'Pays';

  @override
  String get positionWebsite => 'Site web';

  @override
  String get positionTradeFee => 'Frais d’opération';

  @override
  String get positionPriceMonthShort => '1M';

  @override
  String get positionPriceQuarterShort => '3M';

  @override
  String get moreProjections => 'Projections & FIRE';

  @override
  String get moreProjectionsSubtitle => 'Intérêts composés, FIRE & Monte Carlo';

  @override
  String get projectionsTitle => 'Projections & FIRE';

  @override
  String get projectionsTabCompound => 'Composés';

  @override
  String get projectionsTabFire => 'FIRE';

  @override
  String get projectionsTabMonteCarlo => 'Monte Carlo';

  @override
  String get projectionsResetToLive => 'Réinitialiser depuis Sure';

  @override
  String get projectionsResetApplied =>
      'Paramètres réinitialisés avec tes données actuelles.';

  @override
  String get projectionsScenarioBase => 'Base';

  @override
  String get projectionsSaveScenario => 'Enregistrer';

  @override
  String get projectionsSaveScenarioTitle => 'Enregistrer le scénario';

  @override
  String get projectionsScenarioNameLabel => 'Nom du scénario';

  @override
  String get projectionsScenarioNameHint => 'ex. +300 €/mois, Marché baissier';

  @override
  String get projectionsLoadingLiveData => 'Chargement du cash-flow…';

  @override
  String get projectionsPrefilledHint =>
      'Pré-rempli · comptes & cash-flow 12 mois';

  @override
  String get projectionsBasisInvested => 'Patrimoine investi';

  @override
  String get projectionsBasisNetWorth => 'Patrimoine net total';

  @override
  String projectionsProjectedIn(int year) {
    return 'Patrimoine projeté en $year';
  }

  @override
  String get projectionsRealDollarsTag => 'Pouvoir d’achat actuel';

  @override
  String get projectionsNominalTag => 'Nominal';

  @override
  String get projectionsAfterTax => 'Net estimé après impôt';

  @override
  String get projectionsTotalContributed => 'Total versé';

  @override
  String get projectionsCompoundGains => 'Intérêts composés';

  @override
  String get projectionsMonthlyIncomeAtHorizon => 'Rente mensuelle (SWR)';

  @override
  String get projectionsEffectiveRate => 'Taux annuel effectif';

  @override
  String projectionsInflectionCallout(int year, int years) {
    return 'Point d’inflexion en $year (année $years) : les gains annuels dépassent ton effort d’épargne.';
  }

  @override
  String get projectionsPrincipal => 'Capital initial';

  @override
  String get projectionsContributions => 'Versements';

  @override
  String get projectionsGains => 'Gains';

  @override
  String get projectionsParameters => 'Paramètres';

  @override
  String get projectionsStartingCapital => 'Capital de départ';

  @override
  String get projectionsContributionStart =>
      'Premier versement (simulation seulement)';

  @override
  String get projectionsContributionStartNow => 'Ce mois-ci';

  @override
  String get projectionsMonthlyContribution => 'Versement mensuel';

  @override
  String get projectionsExpectedReturn => 'Rendement annuel attendu';

  @override
  String get projectionsHorizon => 'Horizon';

  @override
  String projectionsYearsCount(int years) {
    return '$years ans';
  }

  @override
  String get projectionsAdjustInflation => 'Ajuster à l’inflation';

  @override
  String get projectionsAdjustInflationSubtitle =>
      'Afficher le patrimoine en pouvoir d’achat d’aujourd’hui';

  @override
  String get projectionsInflationRate => 'Inflation attendue';

  @override
  String get projectionsTaxOnGains => 'Fiscalité estimée sur les gains';

  @override
  String get projectionsFireNumber => 'Objectif FIRE';

  @override
  String projectionsFireProgress(String percent) {
    return '$percent atteint';
  }

  @override
  String get projectionsCurrentPassiveIncome => 'Rente actuelle / mois';

  @override
  String get projectionsMonthlyExpenses => 'Dépenses mensuelles';

  @override
  String get projectionsFireMilestones => 'Paliers FIRE';

  @override
  String get projectionsLeanFire => 'Lean FIRE';

  @override
  String get projectionsLeanFireSubtitle => '75 % des dépenses actuelles';

  @override
  String get projectionsCoastFire => 'Coast FIRE';

  @override
  String projectionsCoastFireSubtitle(int years) {
    return 'Arrêter d’épargner et atteindre FIRE en $years ans';
  }

  @override
  String get projectionsFullFire => 'FIRE';

  @override
  String get projectionsFullFireSubtitle => '100 % des dépenses actuelles';

  @override
  String get projectionsFatFire => 'Fat FIRE';

  @override
  String get projectionsFatFireSubtitle => '150 % des dépenses actuelles';

  @override
  String get projectionsMilestoneReached => 'Atteint';

  @override
  String get projectionsBeyondHorizon => '60+ ans';

  @override
  String projectionsInYears(String years) {
    return 'Dans $years ans';
  }

  @override
  String get projectionsFireAssumptions => 'Hypothèses FIRE';

  @override
  String get projectionsSafeWithdrawalRate => 'Taux de retrait sûr (SWR)';

  @override
  String get projectionsCurrentAge => 'Âge actuel (optionnel)';

  @override
  String get projectionsSetAge => 'Définir l’âge';

  @override
  String projectionsAgeYears(int age) {
    return '$age ans';
  }

  @override
  String get projectionsYearsUnit => 'ans';

  @override
  String get projectionsFireProbability => 'Probabilité d’atteindre FIRE';

  @override
  String projectionsSimulationsBadge(int count) {
    return '$count tirages';
  }

  @override
  String get projectionsPessimistic => 'Pessimiste (P10)';

  @override
  String get projectionsMedian => 'Médian (P50)';

  @override
  String get projectionsOptimistic => 'Optimiste (P90)';

  @override
  String get projectionsRiskProfile => 'Risque & volatilité';

  @override
  String get projectionsVolatility => 'Volatilité annuelle';

  @override
  String get projectionsProfileConservative => 'Prudent (8 %)';

  @override
  String get projectionsProfileBalanced => 'Équilibré (12 %)';

  @override
  String get projectionsProfileEquities => 'Actions (16 %)';

  @override
  String get projectionsProfileGrowthCrypto => 'Dynamique + Crypto (25 %)';

  @override
  String projectionsMonteCarloNote(int count) {
    return 'Basé sur $count trajectoires de marché log-normales selon ton rendement et ta volatilité.';
  }

  @override
  String get byType => 'Par type';

  @override
  String get investmentsTools => 'Outils patrimoniaux';

  @override
  String get rebalanceShort => 'Smart DCA';

  @override
  String get rebalanceTitle => 'Rééquilibrage Smart DCA';

  @override
  String get rebalanceSubtitle =>
      'Simule les achats ou ventes pour te rapprocher de tes cibles.';

  @override
  String get rebalanceContributionLabel => 'Montant à investir';

  @override
  String get rebalanceBuyOnly => 'Achats seuls';

  @override
  String get rebalanceFull => 'Achats et ventes';

  @override
  String rebalanceTargetShort(String target) {
    return 'cible $target';
  }

  @override
  String get concentrationTitle => 'Concentration';

  @override
  String concentrationSingleAlert(String label, String weight) {
    return '$label représente $weight de ton portefeuille.';
  }

  @override
  String concentrationTop3Alert(String weight) {
    return 'Le Top 3 représente $weight de ton portefeuille.';
  }

  @override
  String get moreFees => 'Analyseur de frais';

  @override
  String get moreFeesSubtitle => 'Frais payés, TER des ETF & impact composé';

  @override
  String get feesTitle => 'Analyseur de frais';

  @override
  String get feesTabReal => 'Payés';

  @override
  String get feesTabOngoing => 'TER et frais';

  @override
  String get feesTabDrag => 'Impact';

  @override
  String get feesResetDefault => 'Valeur par défaut';

  @override
  String get feesTotalPaid => 'Total des frais payés';

  @override
  String get feesTradingFees => 'Courtage & échanges';

  @override
  String get feesAccountBankFees => 'Frais de compte & banque';

  @override
  String get feesTradedVolume => 'Volume échangé';

  @override
  String get feesVolumeRatio => 'Frais / volume';

  @override
  String get feesNoPaidFees => 'Aucun frais enregistré sur cette période.';

  @override
  String get feesByAccount => 'Par compte';

  @override
  String get feesBySecurity => 'Par titre';

  @override
  String feesEventCount(int count) {
    return '$count frais';
  }

  @override
  String get feesWeightedRate => 'Taux de frais courants pondéré';

  @override
  String get feesEstimatedAnnualCost => 'Coût annuel estimé';

  @override
  String get feesTerVsWrapper => 'TER + Enveloppe';

  @override
  String feesHighFeeAlert(int count) {
    return '$count position(s) ou enveloppe(s) à frais élevés détectée(s) (≥ 0,50 %/an).';
  }

  @override
  String get feesHoldingsTerHeader => 'TER par titre (toucher pour modifier)';

  @override
  String get feesAccountsWrapperHeader =>
      'Frais d’enveloppe par compte (toucher pour modifier)';

  @override
  String get feesSourceCustom => 'Personnalisé';

  @override
  String get feesSourceAuto => 'TER auto';

  @override
  String get feesSourceUnset => 'Non défini (0 %)';

  @override
  String feesDragHeadline(int years) {
    return 'Manque à gagner des frais sur $years ans';
  }

  @override
  String feesDragComparison(String current, String target) {
    return 'Actuel $current vs cible $target';
  }

  @override
  String feesExtraFireDelay(int months) {
    return 'Cet écart de frais retarde ton objectif FIRE d’environ $months mois.';
  }

  @override
  String feesDragCurrentCurve(String rate) {
    return 'Actuel ($rate)';
  }

  @override
  String feesDragTargetCurve(String rate) {
    return 'Cible ($rate)';
  }

  @override
  String get feesDragLostLabel => 'Perdu en frais';

  @override
  String get feesTargetFeeRate => 'Taux de frais cible';

  @override
  String get scenarioSelector => 'Scénario';

  @override
  String get scenarioActive => 'Actif';

  @override
  String get scenarioDraft => 'Brouillon';

  @override
  String get scenarioActions => 'Actions du scénario';

  @override
  String get scenarioSaveCopy => 'Enregistrer une copie';

  @override
  String get scenarioMakeActive => 'Définir comme actif';

  @override
  String get scenarioDiscardTitle => 'Abandonner le brouillon ?';

  @override
  String get scenarioDiscard => 'Abandonner le brouillon';

  @override
  String get scenarioDeleteTitle => 'Supprimer ce scénario ?';

  @override
  String get scenarioConflictHint =>
      'Le scénario a changé sur Sure. Abandonne le brouillon pour le recharger ou enregistre une copie.';

  @override
  String scenarioFireComparison(String delta) {
    return 'Par rapport à l’actif · FIRE $delta ans';
  }

  @override
  String scenarioAllocationComparison(String ticker, String delta) {
    return 'Par rapport à l’actif · $ticker $delta pts';
  }

  @override
  String get filterGrouping => 'Regroupement';

  @override
  String get filterPeriod => 'Période';

  @override
  String get filterSort => 'Tri';

  @override
  String get filterPortfolio => 'Portefeuille';

  @override
  String get filterAccountType => 'Type de compte';

  @override
  String get filterCurrency => 'Devise';

  @override
  String get filterCategory => 'Catégorie';

  @override
  String get scenarioDeactivate => 'Retirer le statut actif';

  @override
  String get filterLogLevel => 'Niveau des journaux';

  @override
  String get filterOtherPeriods => 'Autres périodes';

  @override
  String get filterFilters => 'Filtres';

  @override
  String get performanceTodayShort => 'Jour';

  @override
  String get performanceYtdShort => 'Janv.';

  @override
  String recentTransactionsUncategorizedShortCount(int count) {
    return 'Sans cat. · $count';
  }

  @override
  String get projectionsCapitalSource => 'Source du capital';

  @override
  String get projectionsCapitalManual => 'Montant saisi';

  @override
  String get investmentsPositionsShort => 'Pos.';

  @override
  String get investmentsAllocationShort => 'Répart.';

  @override
  String get investmentsPerformanceShort => 'Perf.';
}
