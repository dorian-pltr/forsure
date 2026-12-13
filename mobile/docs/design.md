# ForSure mobile design

This is the canonical design and UI-content guide for the Flutter app. It applies
to new work and to changes in existing screens. Web rules remain in
`docs/llm-guides/design-system.md`; neither guide replaces the other.

## Product character

ForSure is a quiet financial instrument. Its job is to help someone understand a
position, make a decision or complete an action—not to expose every internal
mechanism that produced the screen.

The interface follows five rules:

1. **Useful signal before visual noise.** A number, label or status must help
   interpret a value, make a decision or recover from a problem.
2. **One fact, one visible home.** Do not repeat a value between a summary, its
   chart, a caption and an adjacent disclosure.
3. **Domain before machinery.** Valuation dates and coverage matter; routine
   cache activity, raw tool names and implementation details do not need a
   permanent place in the UI.
4. **Progressive disclosure.** Keep the main path short. Put diagnostics,
   methodology, exceptional coverage and advanced parameters in the relevant
   detail, tooltip or existing advanced view.
5. **Minimalism never changes meaning.** Do not remove a currency, coverage
   warning, assumption or distinction between financial measures merely to make
   a screen shorter.

Minimalism is achieved by removing duplication, not by making essential text
smaller, lower contrast or harder to reach.

## Foundations

### Tokens and themes

- The canonical token source is `design/tokens/sure.tokens.json`.
- `lib/theme/sure_tokens.dart` is generated. Do not edit it manually; use
  `node mobile/tool/generate_sure_tokens.mjs` after an intentional token change.
- Resolve semantic colors with `SureColors.of(context).palette`. Use the active
  theme rather than branching on brightness in individual widgets.
- Use `SureTheme.light` and `SureTheme.dark`; check both for shared components.
- Do not introduce raw Material palette colors for financial meaning. Use
  `success`, `destructive`, `warning`, `info`, `textPrimary`, `textSecondary`
  and the other semantic tokens according to their purpose.
- Use `SureSpacing` for gaps and padding. Component dimensions and hairlines can
  remain literals when they are sizing rather than spacing-scale steps.
- Use the existing radii and shadows through shared components. Do not add a new
  card shape to create visual emphasis.

### Typography and numbers

- Geist is the UI face; retain the registered fallbacks. Geist Mono is for code
  or diagnostic content, not a requirement for every amount.
- Use the theme text roles instead of creating a parallel type scale.
- Use `SureMoney.tabular` for neutral balances and totals. Use `MoneyText` or
  `SureMoney.style` when an amount has directional meaning.
- Keep amounts readable without depending on color. A sign, accessible label or
  surrounding text must carry the same meaning as green/red styling.
- Preserve locale-aware formatting and the currency's actual precision. Privacy
  masking applies to every amount, rate and quantity in scope.

### Existing primitives

Reach for these before creating a new shape:

| Need | Component |
| --- | --- |
| Content surface | `SureCard` |
| Grouped navigation or settings | `SureListGroup`, `SureListRow` |
| Compact filter or grouping | `SureFilter` |
| Monetary gain/loss | `SureGainBadge` |
| Loading, empty or recoverable error state | `SureStatus`, `SureNotice` |
| Pull to refresh | `SureRefreshScrollView` |
| Shared time-series interaction | `SureTimeSeriesChart` |
| Buttons, fields, icons and selection | `SureButton`, `SureTextField`, `SureIcon`, `SureSelectField` |

A repeated hand-built shape is a signal to improve or extract a primitive, not
to copy the shape into another screen.

## Information hierarchy

A screen should normally read in this order:

1. title and primary action;
2. current context, such as the selected period or account;
3. primary value or decision;
4. supporting KPIs or visualization;
5. details, methodology and exceptional diagnostics.

### Titles and freshness

- Do not show `Récupéré…` when cached data is fresh and usable.
- Loading may show a spinner and its short status.
- Stale data and refresh failures remain visible and actionable where retry is
  available.
- A retrieval timestamp is not a valuation date. Keep valuation, position,
  payment and business-effective dates in the content that they qualify.
- The dedicated synchronization screen is the home for routine per-provider
  sync dates and statuses.

### Cards and lists

- Do not add a subtitle that merely paraphrases the row title or destination.
- Do not repeat a currency code beneath an amount already formatted with that
  currency. Multi-currency filters use one explicit ISO code.
- Avoid repeating the same unavailable or warning status on every child row.
  Keep the explanation at the meaningful global/subtotal level and use `—` for
  an unavailable individual value.
- Hide a breakdown when it contains only the same single entity and values as
  the summary. Preserve genuine multi-account and multi-wallet breakdowns.
- Merge a KPI with its alert when both contain the same subject and percentage.
  Keep the alert's semantic color and accessibility.
- Right-aligned value columns must fill their allocated width before applying
  `CrossAxisAlignment.end`; a loose flexible column can otherwise shrink around
  its content and leave the values visibly misaligned with the row affordance.
- Top-level tabbed screens (`Investissements`, `Projections`, `Frais`) use
  `SureSpacing.sm` (6 pt) above the `SureSegmentedControl` and a single
  `SureSpacing.lg` (12 pt) gap between the `SureSegmentedControl` and the
  filters or controls below it. Do not stack an extra top `SliverPadding`
  below the selector; every tab shares the same single gap.

## Financial meaning

Visual consistency must not collapse different measures into one label.

- **Plus-value latente** compares current value with the cost of held units.
- **Gain sur la période** presents the monetary gain for the selected period,
  alongside its period return. Its percentage may be TWR and must not be renamed
  as if it were the latent gain.
- **TRI annualisé** is a separate personal-return measure. It is not a duplicate
  of either measure above.
- Current, after-operation and target allocation weights can legitimately
  differ. Keep all three when they explain a Smart DCA result.
- Preserve distinctions between with/without cash, invested/net wealth,
  nominal/current purchasing power and before/after tax.

When two return rows are adjacent, use the same visual grammar: badge first,
secondary label second, equivalent typography and spacing. Similar presentation
does not imply identical calculation.

## Periods, estimates and coverage

- The selected period filter is the only routine visible reminder of the period
  on position cards. Do not repeat its dates under every group and wallet.
- Keep actual observed dates accessible when coverage is partial or estimated,
  using the existing badge note, details or graph context rather than another
  permanent caption.
- `Estimé` must remain when a displayed value is not fully verified. Removing
  dates never removes the need to qualify an estimate.
- Keep `Jours rapprochés uniquement` or the equivalent coverage warning when it
  prevents an incomplete period from being read as complete.
- A full, exact period needs no additional coverage caption.
- Prefer six frequent period shortcuts and an `Autres périodes` path over a
  single menu containing every shortcut, custom dates and several years.
- Never invent zero history before an account's first reliable observation to
  make a curve or period look complete.

## Charts

The default chart rule is **one summary at rest, details during inspection**.

- A KPI above a chart owns the default headline value. Do not repeat the same
  year, percentile, rate or final amount in the chart header at rest.
- During touch, pointer or keyboard inspection, show the selected point's date
  and value. Restore the canonical summary when selection ends.
- Percentile KPIs own their default values. Chart lines remain distinguishable;
  their values can be exposed during selection and through semantics.
- Do not print a custom start/end range immediately above a chart when its axes
  already show those dates. Keep range context in empty/error states where no
  axis is available.
- Show minimum and maximum prices in one place. If the chart axis already owns
  them, do not add a second extrema card solely to repeat the prices.
- Milestones must add information beyond the selected horizon's final value.
  Hide milestones at or beyond that horizon.
- Do not replace a removed redundant legend with a longer explanation.
- Preserve `Semantics`, spoken values, increase/decrease actions and non-color
  cues when removing visible duplication.

## Forms and configuration

- A required marker and a permanent `Obligatoire` helper are redundant. Keep the
  label and validation error.
- Do not repeat `Facultatif`, the displayed default or the next obvious menu
  action in helper text.
- Keep domain constraints that prevent invalid financial input. Move occasional
  instructions, such as a split-entry sign rule, into a nearby tooltip or info
  control.
- One destination needs one obvious entry point. Avoid a settings icon and a
  second card that open the same configuration screen.
- Examples belong in a field hint or contextual help, not in a permanent stack
  of sample URLs.
- Authentication, offline, invitation, conflict and destructive-action warnings
  stay explicit. Minimalism must never weaken their confirmation or recovery
  path.

## Assistant and diagnostics

- Do not expose raw function/tool names as decorative chips in a conversation.
- Do not attach unexplained numeric counters to navigation rows.
- Keep message content, useful timestamps, delivery errors and retry controls.
- Diagnostic implementation details belong in the diagnostic journal or an
  intentional support surface, not in the primary financial workflow.

## Empty, loading and error states

- Give an empty state one clear title and, only when needed, one action that is
  not already obvious on screen.
- Do not instruct someone to use pull-to-refresh or tap `+` when that same
  visible affordance already communicates the action.
- Keep cached content visible during recoverable refreshes. Use the shared
  status and notice components rather than clearing the screen.
- Preserve offline state, pending operation counts and synchronization failures.

## Writing and localization

- Use concise, plain French in sentence case. Name the user-visible result, not
  the subsystem that implements it.
- A label labels, an action starts with a clear verb, and a confirmation uses
  the same action name as its button.
- Do not introduce a longer paragraph to compensate for a redundant label that
  was removed.
- Keep warnings specific: what happened, what is affected and how to recover.
- Use the existing ARB/localization workflow for every user-facing string. Check
  French, English and Swedish rather than hard-coding a French label in Dart.
- Reuse an existing accurate key before adding another near-duplicate string.

## Accessibility, privacy and responsive checks

Every shared UI change must account for:

- 320 and 390 logical-point widths;
- light and dark themes;
- expanded text, including the existing 1.25× preview coverage;
- touch/pointer chart inspection and keyboard/semantics equivalents;
- a non-color indication of gain, loss, warning and selection;
- minimum 44-point targets for compact controls;
- amount hiding across values, badges, quantities and chart spoken labels;
- no horizontal overflow or an unreadable wrapped financial row.

## Verification and definition of done

A UI change is complete when:

1. the visible duplication is gone and the remaining information still has one
   accessible home;
2. calculations, fixtures and API contracts are unchanged unless the task
   explicitly concerns them;
3. focused widget tests cover both the resting UI and interaction/disclosure
   state, plus complete/partial financial coverage where relevant;
4. the existing investment, navigation and affected screen tests pass;
5. Flutter analysis and the full mobile test suite pass in GitHub Actions;
6. an iPhone simulator smoke run passes for release candidates;
7. the reviewer has checked the diff against this guide and
   `docs/llm-guides/mobile-ui.md`.

Use the existing synthetic preview capture workflow when visual evidence is
needed; do not use personal financial data for fixtures or screenshots.
