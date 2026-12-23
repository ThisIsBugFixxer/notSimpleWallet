# Developer Notes

This document describes the current architecture and the conventions contributors should follow when changing notSimpleWallet.

For the app's user-facing overview and feature list, see [README.md](README.md).

## 1. Architecture at a glance

The project is organised around a simple separation of responsibilities:

- **Screens** display state and coordinate user interactions.
- **Widgets** are reusable SwiftUI building blocks.
- **Calculators** contain calculations and validation that should be independently testable.
- **Repositories/managers** own application-level data operations and write to SwiftData.
- **Persistence services** perform operations that need a `ModelContext`, including budget refresh and recurring transaction generation.
- **AppDependencies** constructs and owns the shared persistence and manager graph.

Keep each layer focused. Avoid moving database operations into views or presentation logic into calculators.

## 2. App startup and dependency injection

Startup begins in `App/MyApp.swift`.

1. `MyApp` creates one `AppDependencies` instance.
2. `AppDependencies` creates the SwiftData `ModelContainer`, obtains its main context and constructs the managers and cache manager.
3. The dependencies are injected into the SwiftUI environment.
4. `AppRootView` reads the dependencies and owns the shared `AppRouter`.
5. The root selects a platform layout through `PlatformRootLayout`.

Use the environment rather than constructing managers in individual screens:

```swift
@Environment(AppDependencies.self) private var dependencies

private var transactionManager: TransactionManager {
    dependencies.transactionManager
}
```

Do not create a second `ModelContainer` or manager graph inside a screen. Tests can create `AppDependencies(inMemory: true)` to use an in-memory store.

## 3. Navigation and platform layouts

### Shared navigation state

`Navigation/AppRouter.swift` owns the selected wallet, selected section and app-level presentation state. `AppSection.swift` defines the main destinations:

- Dashboard
- Transactions
- Recurring Transactions
- Budgets

Keep navigation decisions in the router or root layout rather than duplicating section state across feature screens.

### Platform layout selection

`Screens/Root/PlatformRootLayout.swift` selects the root implementation at compile time:

- iOS uses `IOSRootLayout`, which adapts between compact and regular layouts.
- macOS uses `MacRootLayout`.

iOS compact and regular layouts are separated because the interaction model genuinely differs. The compact layout uses an overlay sidebar; the regular layout uses a split view. macOS retains a conventional collapsible sidebar.

Put platform-specific screen implementations under the relevant `iOS/` or `macOS/` folder only when the UI or interaction actually differs. Prefer one shared file when only a small platform value or modifier changes. Keep small conditional view modifiers in `Widgets/PlatformModifiers.swift` rather than scattering `#if` helpers across the project.

## 4. Data flow and persistence

### Views read; managers write

Feature screens may use `@Query` to observe SwiftData models. They should call managers for operations that create, update or delete data.

Screens should not:
- Create their own `ModelContext`.
- Perform direct context inserts, deletes or saves.
- Reimplement manager validation or persistence rules.

Managers receive the shared context from `AppDependencies`. Keep validation and write operations in the manager that owns the relevant domain.

### Budget cache invalidation

The current write path is:

1. A manager changes stored data.
2. The manager invalidates the affected wallet through `CacheManager`.
3. Invalidation removes matching in-memory cache entries and marks persisted `BudgetSummary` records dirty.
4. The calling write operation saves the shared context.
5. Dashboard and budget screens observe the summary state and request a refresh when it is dirty or stale.

When a transaction changes wallet, invalidate both the previous wallet and the new wallet. When changing any data that affects a budget, make sure the relevant wallet summary is invalidated.

The cache is an optimisation, not the source of truth. A dirty or stale summary must not be treated as authoritative.

## 5. Financial rules

### Wallet financial periods

Do not assume that a financial month starts on day 1.

Use `BudgetPeriodCalculator` and `FinancialPeriodRules` for period boundaries. A wallet's `periodStartDay` defines its monthly cycle. The effective day is adjusted for shorter calendar months.

Use the shared calculator rather than writing date-boundary logic independently in a screen, manager or widget. Period end dates are inclusive: use `BudgetPeriod.dateRange(calendar:)` to get the exclusive next-day boundary for filtering and queries.

### Income and expenses

Transactions store a signed `Decimal` amount:

- Expenses are negative.
- Income is positive.

Budget calculations derive:
- Total expenses from negative transaction values.
- Total income from positive transaction values.
- Net spending as expenses minus income.
- Remaining budget as budget amount minus net spending.

Do not introduce a second independent direction or sign convention in a new feature. Use the transaction form and manager APIs, which accept a positive user-entered amount and apply the correct sign when saving.

### Recurring transactions

A `RecurringTransaction` is a rule, not a historical transaction entry. `RecurringTransactionGenerator` creates a `WalletTransaction` occurrence and records the rule's generation checkpoint.

Important current behaviour:
- Generated occurrences are normal wallet transactions.
- Generated transactions retain a reference to the recurring rule.
- Generation checks for an existing occurrence before creating another.
- The current generator processes the eligible occurrence for the current period; it deliberately does not backfill every missed earlier period.
- Recurring rules are not edited in place in the current manager API; the manager reports that editing is unsupported. Replace a rule by deleting it and creating a new one.
- Deleting a rule does not mean historical generated transactions should be deleted.

Preserve the duplicate protection and transaction/checkpoint consistency when changing recurring generation.

## 6. Models and safe UI snapshots

SwiftData models live in `Models/`. Examples include `Wallet`, `WalletTransaction`, `RecurringTransaction`, `TransactionCategory` and `BudgetSummary`.

Use `Decimal` for money. Do not use `Double` as the stored monetary representation.

### TransactionSnapshot

Use `TransactionSnapshot` when a view or row may outlive the underlying SwiftData model, particularly during deletion animations or when a detail presentation can remain visible while a record is removed.

A snapshot is a plain value copy of the transaction fields needed by the UI. It prevents the UI from reading a deleted SwiftData backing object.

When adding a new screen that retains selected transaction state, prefer storing the transaction ID or a snapshot rather than keeping a model reference across a deletion boundary. Re-fetch the model through `TransactionManager` when an operation needs to update or delete it.

## 7. Categories

Custom category records provide the category name, symbol and colour. Transactions retain a `categoryID` reference to a custom category. The legacy `SpendingCategory` enum remains on the transaction model for compatibility and fallback behaviour.

Use `TransactionCategoryResolver` to resolve a category from the custom ID and legacy value. Avoid duplicating category matching logic in individual screens.

Category setup and migration are initiated by the root view through `CategoryManager.seedDefaultsAndMigrate()`. Keep category creation, migration and deletion rules in `CategoryManager`, not in UI components.

## 8. Calculators and formatting

Calculators should work with plain values and contain no SwiftUI presentation code. Keep period boundaries in `BudgetPeriodCalculator`, dashboard figures in `DashboardCalculator`, transaction history filtering, sorting, totals and grouping in `TransactionHistoryCalculator`, budget screen figures in `BudgetScreenCalculator`, and category matching in `TransactionCategoryResolver`.

Use shared formatting helpers:
- `MoneyFormatter` for monetary display.
- `TransactionCategoryColor` and the colour initialisers for category colours.

Do not hand-roll currency strings or category colour parsing in each view. Read typed amounts with `MoneyFormatter.amount(from:)` and prefill amount fields with `MoneyFormatter.editingText(for:)`, so both follow the user's decimal separator. Do not hardcode a locale in app code; tests pass one explicitly.

## 9. UI and reusable widgets

Reusable components belong in `Widgets/`. Keep feature-specific composition in the relevant screen.

Before adding a new component, check whether an existing widget already serves the same purpose. If a widget is shared by multiple screens, give it clear inputs and callbacks rather than coupling it to a particular screen's state.

Keep platform differences at the presentation boundary. Shared widgets should not need to know whether they are being displayed in an iPhone compact layout, an iPad split view or a macOS window unless that difference is part of the widget's explicit API.

## 10. Testing

Tests live in `notSimpleWalletTests/`.

The existing suite includes coverage for:
- Dashboard calculations
- Budget screen calculations
- Budget/recurring date calculations
- Transaction category resolution
- Transaction history filtering, sorting and grouping
- Transaction period calculation
- Transaction form validation
- Money formatting
- Recurring transaction creation flows

When adding or changing a rule:
1. Put the calculation or validation in a testable calculator/helper where practical.
2. Add focused tests for normal cases and boundary conditions.
3. For financial periods, cover start days near month-end and months with fewer days.
4. For money, include income, expenses, zero/invalid values and rounding/display cases where relevant.
5. For recurring generation, test duplicate prevention and checkpoint behaviour.
6. Use in-memory dependencies or the existing test support helpers for persistence tests.

Do not rely only on visual testing for financial calculations.

## 11. Suggested contribution workflow

1. Check the existing implementation before creating a new abstraction.
2. Identify whether the change belongs in a screen, widget, calculator, manager/repository or persistence service.
3. Keep changes within the responsible layer where possible.
4. Add or update tests for changed business rules.
5. Run the relevant test target in Xcode.
6. Build for the platform(s) affected by the change.
7. Check both compact and regular iOS layouts when shared UI is affected; also check macOS if the shared component is used there.
8. Keep the pull request focused and describe user-visible changes, architectural changes and tests performed.

## 12. Contribution notes

- Prefer small, cohesive pull requests.
- Preserve existing behaviour unless the change explicitly requires a behaviour change.
- Do not add dependencies for functionality already available in Swift, SwiftUI or the existing packages without a clear reason.
- Avoid force-unwrapping values that can fail based on user data or calendar boundaries.
- Keep names consistent with the existing domain language.
- Update this document when an architectural decision changes; update `README.md` when user-facing features change.
- Do not document planned behaviour as implemented behaviour.

## 13. Current implementation notes

These notes describe the code on the current `main` branch inspected when this document was written. They are intentionally specific:

- The current recurring generator creates eligible current-period occurrences and does not backfill every missed period.
- Recurring-rule editing is currently unsupported by `RecurringTransactionManager`; replacing a rule is the supported path.
- `TransactionHistoryView` uses an adaptive single-column / split presentation. On iOS it uses two panes when the Transactions content column is at least 680 points wide, in any orientation; narrower layouts keep the list full-width, open filters from a toolbar button and present details as a sheet. macOS always uses two panes. The width rule is `PlatformLayout.usesTwoPanes` in `Widgets/PlatformModifiers.swift`. Search is a field in `TransactionFilterPanel`.
- Both layouts keep the selected transaction ID rather than a SwiftData model reference. `TransactionDetailContent` observes the record with `@Query` and handles edit and delete for both the sheet and the panel.
- Transaction history periods are derived by `TransactionPeriodCalculator`. Monthly periods delegate to `BudgetPeriodCalculator`, keeping the wallet's configured start day consistent with dashboard financial periods. The filter supports All, Daily, Weekly, Monthly, Yearly and Custom scopes. All is unbounded; the spending breakdown uses the same selected date scope as the transaction list. All groups by the wallet's configured financial months, Daily is ungrouped, Weekly groups by day, Monthly groups by week ranges clipped to the wallet financial month, Yearly groups by month, and Custom has no date-group headers.
- `TransactionHistoryCalculator` applies the type, origin, text, multiple-category and sort filters to the active period, and the view calculates it once per update. The category chart ignores the category selection so other categories stay available. It reuses `DashboardCalculator.categoryTotals` and the interactive `SpendingBreakdownCard`: Transactions binds the card's tap callback to its multi-select filter, while Dashboard uses a local single selection that only updates the card total.
- Transactions store signed amounts; direction is inferred from the sign in budget calculations.
- Categories use a custom category ID with a legacy enum fallback.

Keep these notes current as the code evolves.
