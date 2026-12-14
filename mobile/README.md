# ForSure

ForSure is a Flutter companion for your self-hosted [Sure](https://github.com/we-promise/sure) server. See the [installation and release guide](../README.md) for the iOS build distributed through FlareStore.

## About

This app is a mobile companion to the [Sure personal finance management system](https://github.com/we-promise/sure). It provides basic functionality to:

- **Login** - Authenticate with your Sure Finances server
- **View Balance** - See all your accounts and their balances

For more detailed technical documentation, see [docs/TECHNICAL_GUIDE.md](docs/TECHNICAL_GUIDE.md).

## Design and UI conventions

Read [docs/design.md](docs/design.md) before changing mobile screens, shared
widgets, charts or UI copy. It defines the token architecture, financial
vocabulary, minimalist information hierarchy, chart interactions, accessibility
and review expectations. The agent-focused workflow and validation checklist
live in [docs/llm-guides/mobile-ui.md](../docs/llm-guides/mobile-ui.md).

## Features

- 🔐 Secure authentication with OAuth 2.0
- 📱 Cross-platform support (Android & iOS)
- 💰 View all linked accounts
- 🎨 Material Design 3 with light/dark theme support
- 🔄 Token refresh for persistent sessions
- 🔒 Two-factor authentication (MFA) support

## Requirements

- Flutter SDK >= 3.0.0
- Dart SDK >= 3.0.0
- Android SDK (for Android builds)
- Xcode (for iOS builds)

## Getting Started

### 1. Install Flutter

Follow the official Flutter installation guide: https://docs.flutter.dev/get-started/install

### 2. Install Dependencies

```bash
flutter pub get

# For iOS development, also install CocoaPods dependencies
cd ios
pod install
cd ..
```

### 3. Generate App Icons

```bash
dart run flutter_launcher_icons
```

The generator takes the light and dark iOS artwork from the 1024-pixel files in
`ios/Runner/Assets.xcassets/AppIcon.appiconset`. It derives the tinted iOS icon
from the dark artwork and generates the Android and web icons from
`assets/icon/app_icon.png`. Run this before a local iOS build.

### 4. Configure API Endpoint

Edit `lib/services/api_config.dart` to point to your Sure Finances server:

```dart
// For local development with Android emulator
static String _baseUrl = 'http://10.0.2.2:3000';

// For local development with iOS simulator
static String _baseUrl = 'http://localhost:3000';

// For production
static String _baseUrl = 'https://your-sure-server.com';
```

### 5. Run the App

```bash
# For Android
flutter run -d android

# For iOS
flutter run -d <simulator-device-UDID>
# or
flutter run -d "iPhone 17 Pro"

# For web (development only)
flutter run -d chrome
```

The web build is a browser client, so the server must grant its origin through
CORS. A local `bin/dev` server accepts any `localhost` origin. Any other server
needs the dev server's origin, including its port, in `ALLOWED_ORIGINS`; pass
`--web-port` to keep that port fixed.

## Project Structure

```
.
├── lib/
│   ├── main.dart              # App entry point
│   ├── models/                # Data models
│   │   ├── account.dart
│   │   ├── auth_tokens.dart
│   │   └── user.dart
│   ├── providers/             # State management
│   │   ├── auth_provider.dart
│   │   └── accounts_provider.dart
│   ├── screens/               # UI screens
│   │   ├── login_screen.dart
│   │   └── dashboard_screen.dart
│   ├── services/              # API services
│   │   ├── api_config.dart
│   │   ├── auth_service.dart
│   │   ├── accounts_service.dart
│   │   └── device_service.dart
│   └── widgets/               # Reusable widgets
│       └── account_card.dart
├── android/                   # Android configuration
├── ios/                       # iOS configuration
├── pubspec.yaml               # Dependencies
└── README.md
```

## API Integration

This app integrates with the Sure Finances Rails API:

### Authentication
- `POST /api/v1/auth/login` - User authentication
- `POST /api/v1/auth/signup` - User registration
- `POST /api/v1/auth/refresh` - Token refresh

### Accounts
- `GET /api/v1/accounts` - Fetch user accounts

### Transactions
- `GET /api/v1/transactions` - Get all transactions (optionally filter by `account_id` query parameter)
- `POST /api/v1/transactions` - Create a new transaction
- `PUT /api/v1/transactions/:id` - Update an existing transaction
- `DELETE /api/v1/transactions/:id` - Delete a transaction

#### Transaction POST Request Format
```json
{
  "transaction": {
    "account_id": "2980ffb0-f595-4572-be0e-7b9b9c53949b",  // required
    "name": "test",  // required
    "date": "2025-07-15",  // required
    "amount": 100,  // optional, defaults to 0
    "currency": "AUD",  // optional, defaults to your profile currency
    "nature": "expense"  // optional, defaults to "expense", other option is "income"
  }
}
```

## CI/CD

The app includes automated CI/CD via GitHub Actions (`.github/workflows/flutter-build.yml`):

- **Triggers**: On push/PR to `main` branch when Flutter files change
- **Android Build**: Generates release APK and AAB artifacts
- **iOS Build**: Generates iOS release build (unsigned)
- **Quality Checks**: Code analysis and tests run before building
- **TestFlight**: `mobile-release` (mobile tags) triggers `.github/workflows/ios-testflight.yml` for signed App Store Connect uploads as part of one release flow

See [docs/iOS_TESTFLIGHT.md](docs/iOS_TESTFLIGHT.md) for required secrets and setup.

### Downloading Build Artifacts

After a successful CI run, download artifacts from the GitHub Actions workflow:
- `app-release-apk` - Android APK file
- `app-release-aab` - Android App Bundle (for Play Store)
- `ios-build-unsigned` - iOS app bundle (unsigned, see [iOS build guide](docs/iOS_BUILD.md) for signing)

## Building for Release

### Android

```bash
flutter build apk --release
# or for App Bundle
flutter build appbundle --release
```

Android release metadata comes from `pubspec.yaml` (`version: <name>+<code>`). Keep the numeric build code increasing for every release so Android can install upgrades over older APKs.

### iOS

```bash
# Ensure CocoaPods dependencies are installed first
cd ios && pod install && cd ..

# Build iOS release
flutter build ios --release
```

For detailed iOS build instructions, troubleshooting, and CI/CD setup, see [docs/iOS_BUILD.md](docs/iOS_BUILD.md).

## Future Expansion

This app provides a foundation for additional features:

- Transaction history
- Account sync
- Budget management
- Investment tracking
- AI chat assistant
- Push notifications
- Biometric authentication

## Android release version codes

Release CI leaves `pubspec.yaml` unchanged and supplies Flutter's `--build-name`
(CalVer for canonical releases) and `--build-number` (Android `versionCode`).
The shared `flutter-build.yml` allocates UTC seconds since 2020-01-01 once per
Android build attempt, using the same code for its APK and AAB. Android builds
are serialized across callers to avoid simultaneous allocations. A later rebuild,
including a retry of a run containing this workflow change, receives a newer code.
Uploading an already-built artifact preserves its original code; do not upload
older bundles after newer ones or reuse a code already accepted by Google Play.

The allocator rejects codes at or below the legacy `20260402` baseline or above
Google Play's `2100000000` limit (reached in 2086). It does not query Play Console:
any independently uploaded higher code must be accounted for before switching.
The checked-in `version: 0.0.0-dev+0` is a development placeholder, not a
publishable version. Android CI always replaces its build number. Unsigned iOS
CI strips `-dev` from the marketing version and explicitly uses build number `1`;
signed TestFlight builds continue to supply their existing timestamp build number.

For local native builds, supply a positive build number (for example,
`flutter build apk --debug --build-number=1`). For iOS, also supply a numeric name:
`flutter build ios --no-codesign --build-name=0.0.0 --build-number=1`.
A lower Android code cannot upgrade an installed higher-code app: uninstall the
existing app or explicitly use a higher code. Direct native packaging of the raw
`0.0.0-dev+0` placeholder is not a supported distribution path.

## License

This project is distributed under the AGPLv3 license.

### Preview and exercise mobile navigation locally

From the `mobile` directory, the widget test renders the production investment screens with synthetic holdings. It exercises French text, light and dark themes, expanded text, touch selection, mouse hover and privacy mode. To save PNGs while iterating, use an existing directory:

```sh
mkdir -p /tmp/sure-mobile-preview
flutter test --dart-define=SURE_PREVIEW_DIR=/tmp/sure-mobile-preview test/screens/investments_mobile_test.dart test/screens/main_navigation_screen_test.dart test/screens/secondary_routes_test.dart
```

The snapshots use 320 and 390 logical points. This test runs on Linux or macOS with the same Flutter version as the iOS build.

### Shared ForSure finance calculations

Keep finance formulas in pure Dart under `lib/models` and `lib/services`.
The iOS screens and `tool/finance_analytics.dart` call the same engines for
Smart DCA, compound and Monte Carlo FIRE, paid and ongoing fees, and portfolio
performance. Future features that assistants need should expose the same Dart
calculation through the command-line adapter. Put network calls, sync, local
storage and formatting at the edges. Reuse typed models and existing Sure
reads. Cover new inputs and gaps in coverage with synthetic parity fixtures.

Portfolio performance carries a reconciled zero only when cash, total and
positions agree, and no new trade, transaction or nonzero holding intervenes.
For a filter after the last statement, include the statement and intervening
activity as context with the account's `balance_date`. The output stays within
the requested range. `zero_carries` identifies the original statement and
affected interval per account. `zero_carry_days` counts distinct calendar
days. These calculated rows never replace raw statements in sync checks.

Sure owns the synchronized preferences for allocation, FIRE and fees. The
allocation and FIRE editors share scenario selection, draft handling and
explicit saves. Their revisioned sections contain the saved scenarios and the
active ID. The device cache reflects the last confirmed state. A FIRE scenario
can store its first contribution month. An explicit simulation input overrides
that month for a single calculation. The calculator reads JSON on stdin, writes JSON on stdout and has no access to Sure, credentials or tools
that place orders. The JSON contract and preference schema have separate
versions. Change the calculator contract version when making incompatible
changes and update the Hermès adapter with it.

The community iOS workflow builds the Linux executable from the same commit
and pins its Flutter SDK. To build it locally from `mobile` after
`flutter pub get --enforce-lockfile`:

```sh
dart compile exe -DFORSURE_REVISION="$(git rev-parse HEAD)" -o /tmp/forsure-analytics tool/finance_analytics.dart
/tmp/forsure-analytics version
```

Use the selected currency and holdings scope for Smart DCA. The salary funding
workflow has a separate envelope calculation and verified inputs inside the
same Dart engine. Performance reports distinguish requested dates, verified
coverage and observed estimates, including when a wallet joined the series
later or a flow cannot be reconciled.
