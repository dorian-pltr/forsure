# Mobile UI and design review

Read the canonical [ForSure mobile design guide](../../mobile/docs/design.md)
before changing Flutter screens, shared widgets, chart presentation or mobile UI
copy. The web `DS::*` rules do not apply to Flutter, and Flutter widgets must not
be treated as guidance for ERB.

## Implementation workflow

1. Inspect the existing screen, its states and its widget tests before editing.
2. Reuse `Sure*` primitives, semantic tokens and localized strings. Keep finance
   formulas in the shared pure-Dart engines; UI minimalism is not a calculation
   change.
3. Identify the single visible owner of each value, period, status and action.
   Move exceptional context into existing details or tooltips rather than
   adding another permanent caption.
4. Preserve financial meaning, valuation dates, estimates, incomplete coverage,
   privacy masking, accessibility and recovery paths.
5. Test the default and selected/disclosed states. Include narrow width, theme
   and complete/partial fixtures when they apply to the change.

## Focused checks

Run from `mobile` when the SDK is available:

```sh
flutter analyze
flutter test
```

For visual inspection with synthetic fixtures, create an external preview
folder and use the existing capture support:

```sh
flutter test \
  --dart-define=SURE_PREVIEW_DIR=/tmp/sure-mobile-preview \
  test/screens/investments_mobile_test.dart \
  test/screens/main_navigation_screen_test.dart \
  test/screens/secondary_routes_test.dart
```

GitHub Actions is the required validation path when the local SDK is
unavailable. Push the candidate to `validation/...`, then run:

```sh
gh workflow run community-ios.yml --ref <branch>
```

Add `-f build_ios=true` when the candidate also needs an IPA and iPhone
simulator coverage. Verify the run on the candidate commit before integrating
or releasing it.

## Review checklist

- No value is repeated between a KPI and a chart at rest without a reason.
- The selected period is not duplicated across every position card.
- Actual coverage and `Estimé` remain accessible for partial data.
- Fresh cache timestamps are absent; loading, stale and failure states remain.
- Latent gain, period gain/TWR and annualized personal return remain distinct.
- No paraphrasing subtitles, redundant required/optional helpers or duplicate
  navigation entry points were introduced.
- Empty states do not repeat an already visible gesture or action.
- Amounts use tabular figures and semantic colors; meaning never relies on color
  alone.
- Strings are localized, privacy masking still works and 320/390-point layouts
  do not overflow.
- Tests assert the behavior that was removed as well as the information that
  must remain.
