# Developer Notes

This document describes the current architecture and the conventions contributors should follow when changing notSimpleWallet.

For the app's user-facing overview and feature list, see [README.md](README.md).

## 1. Core values

notSimpleWallet is built to feel like a built-in Apple app. These rules guide every change:

1. **Each layer has one job.** Screens show, calculators compute, managers write.
2. **Money must be right.** Store it as `Decimal`, respect each wallet's period start day and test the rules.
3. **Native on each platform.** Platform code lives in platform folders (small `#if` helpers in `PlatformModifiers.swift`), and shared UI is written once.
4. **Wire dependencies in one place,** so tests can build the whole stack in memory.
5. **Deleting data must never crash the UI.** Rows that can outlive a record use a snapshot, such as `TransactionSnapshot`.
6. **Follow the user's locale** for dates and amounts.

## 2. Architecture at a glance

The app is SwiftUI + SwiftData, for iOS and macOS.

```text
Screens --@Query (read)--------------------------> SwiftData
Screens --actions--> Managers --write------------> SwiftData
                     Managers --invalidate-------> CacheManager
Screens --values---> Calculators --figures-------> Screens
Dashboard/Budgets --> CacheManager --> BudgetCalculator --> SwiftData
Managers --note----> SyncJournal ----------------> SwiftData
SwiftData <--------> SyncStore <--> CloudSyncEngine <--> iCloud
```

The project is organised around a simple separation of responsibilities:

- **Screens** display state and coordinate user interactions.
- **Widgets** are reusable SwiftUI building blocks.
- **Calculators** contain calculations and validation that should be independently testable.
- **Repositories/managers** own application-level data operations and write to SwiftData.
- **Sync** (`Persistence/Sync/`) notes local changes, applies remote ones and talks to iCloud.
- **Persistence services** perform operations that need a `ModelContext`, including budget refresh and recurring transaction generation.
- **AppDependencies** constructs and owns the shared persistence and manager graph.

`Shared/` holds code used by both the app and the widget extension (see section 10).

Keep each layer focused. Avoid moving database operations into views or presentation logic into calculators.

## 3. App startup and dependency injection

Startup begins in `App/MyApp.swift`.

1. `MyApp` creates one `AppDependencies` instance.
2. `AppDependencies` creates the SwiftData `ModelContainer`, obtains its main context and constructs the managers and cache manager.
3. The dependencies are injected into the SwiftUI environment.

`AppRootView` then calls `startSync()`, which does nothing in tests or in-memory stores.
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

## 4. Navigation and platform layouts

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

## 5. Data flow and persistence

### Views read; managers write

Feature screens may use `@Query` to observe SwiftData models. They should call managers for operations that create, update or delete data.

Screens should not:
- Create their own `ModelContext`.
- Perform direct context inserts, deletes or saves.
- Reimplement manager validation or persistence rules.

Managers receive the shared context from `AppDependencies`. Keep validation and write operations in the manager that owns the relevant domain.

Every manager write must also tell `SyncJournal` before saving, or the change is never uploaded.

### Budget cache invalidation

A write that affects a budget works like this:

1. A manager validates and applies the change.
2. It calls `CacheManager.invalidate(walletID:)`, which drops that wallet's in-memory entries and marks its persisted `BudgetSummary` records dirty.
3. The manager saves the shared context.
4. The Dashboard or Budgets screen asks `CacheManager` for a fresh summary.

While a summary is dirty, the Dashboard computes its figures live from transactions. The Budgets screen keeps showing the stored figures until the refresh replaces them.

Writes that don't change budget figures (category edits, choosing the default wallet) don't invalidate. When a transaction changes wallet, invalidate both wallets.

A refresh also writes: `BudgetCalculator` first runs recurring generation, then saves the summary. A summary is fresh only if it isn't dirty and was calculated today.

The cache is an optimisation, not the source of truth.

## 6. Financial rules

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
- Deleting a rule keeps its past payments. It removes unedited payments dated after the deletion.
- An occurrence has the same ID on every device, made from the rule ID and its day.

Preserve the duplicate protection and transaction/checkpoint consistency when changing recurring generation.

## 7. Models and safe UI snapshots

SwiftData models live in `Models/`. Examples include `Wallet`, `WalletTransaction`, `RecurringTransaction`, `TransactionCategory`, `BudgetSummary` and `SyncRecordState`.

Use `Decimal` for money. Do not use `Double` as the stored monetary representation.

### TransactionSnapshot

Another device can delete any record while a screen is open. Sheets and confirmations therefore hold a snapshot (`TransactionSnapshot`, `WalletSnapshot`) or an ID, never a model. While wallets are removed, `AppRootView` takes down the screens that show them.

Use `TransactionSnapshot` when a view or row may outlive the underlying SwiftData model, particularly during deletion animations or when a detail presentation can remain visible while a record is removed.

A snapshot is a plain value copy of the transaction fields needed by the UI. It prevents the UI from reading a deleted SwiftData backing object.

History rows, recent-transaction rows and transaction details display snapshots. `RecentTransactionsCard` receives models and converts them when it renders. Recurring-rule rows use `RecurringTransactionSnapshot` in the same way and delete by ID.

When adding a new screen that retains selected transaction state, prefer storing the transaction ID or a snapshot rather than keeping a model reference across a deletion boundary. Re-fetch the model through `TransactionManager` when an operation needs to update or delete it.

## 8. Categories

Custom category records provide the category name, symbol and colour. Transactions retain a `categoryID` reference to a custom category. The legacy `SpendingCategory` enum remains on the transaction model for compatibility and fallback behaviour.

Use `TransactionCategoryResolver` to resolve a category from the custom ID and legacy value. Avoid duplicating category matching logic in individual screens.

Category setup and migration are initiated by the root view through `CategoryManager.seedDefaultsAndMigrate()`. Keep category creation, migration and deletion rules in `CategoryManager`, not in UI components.

## 9. Calculators and formatting

Calculators contain no SwiftUI and never use a `ModelContext`. **Known issue:** several, including `DashboardCalculator` and `TransactionHistoryCalculator`, still take `@Model` objects as read-only inputs, so their tests have to build models. Moving them to plain value types is outstanding; use values such as `TransactionSnapshot` in new code. Keep period boundaries in `BudgetPeriodCalculator`, dashboard figures in `DashboardCalculator`, transaction history filtering, sorting, totals and grouping in `TransactionHistoryCalculator`, budget screen figures in `BudgetScreenCalculator`, category matching in `TransactionCategoryResolver`, and widget figures in `WidgetSnapshotCalculator`, and sync merge rules in `SyncMergeCalculator`.

Use shared formatting helpers:
- `MoneyFormatter` for monetary display.
- `TransactionCategory.displayColor`, or `Color.category(hex:)` where there is no model, for category colours.

Do not hand-roll currency strings or category colour parsing in each view. Read typed amounts with `MoneyFormatter.amount(from:)` and prefill amount fields with `MoneyFormatter.editingText(for:)`, so both follow the user's decimal separator. Do not hardcode a locale in app code; tests pass one explicitly.

## 10. UI and reusable widgets

Reusable components belong in `Widgets/`. Keep feature-specific composition in the relevant screen.

Before adding a new component, check whether an existing widget already serves the same purpose. If a widget is shared by multiple screens, give it clear inputs and callbacks rather than coupling it to a particular screen's state.

Keep platform differences at the presentation boundary. Shared widgets should not need to know whether they are being displayed in an iPhone compact layout, an iPad split view or a macOS window unless that difference is part of the widget's explicit API.

### Home screen and desktop widgets

The extension target is `add_transactionExtension`, in `add_transaction/`.

| Widget | Sizes | Shows |
| --- | --- | --- |
| Amount Left | Small, medium, large | Amount left and a progress bar; medium and large add the amount used |
| Spending by Category | Large | Donut and legend; beyond six categories the smallest are combined |
| Recent Transactions | Large | The five latest transactions of the current period |

All three show the default wallet (or the first one), and tapping anywhere opens Add Transaction for it.

```text
Managers --write--> SwiftData --@Query--> WidgetSync --> WidgetSnapshotCalculator
                                              |
                                              v  App Group
Widget tap <-- widgets <-- WalletProvider <-- WidgetSnapshotStore
    |
    +--> AddTransactionLink --> AppRouter --> root layout
```

- Widgets never open the database. They only read the stored `WidgetSnapshot`.
- `WidgetSync` (in `App/`) rebuilds the snapshot when its data changes or the app becomes active, then reloads all widgets. Managers know nothing about widgets.
- `Shared/` is compiled into both the app and the extension. Keep its types `nonisolated`, because only the app target defaults to the main actor.
- Both targets need the App Group `group.com.priyammehta.notSimpleWallet`.
- When a period ends, widgets ask the user to open the app, because only the app generates recurring transactions.
- `WidgetSnapshotCalculator` reuses `DashboardCalculator`, so their figures follow the dashboard's rules. Add new figures to the snapshot and its calculator, not to a widget view.
- A new widget should use `WalletProvider` and `WalletWidgetContainer`, and be listed in `add_transactionBundle`.

### iCloud sync

```text
Managers --change + note--> SwiftData <--apply-- SyncStore <--records--> CloudSyncEngine <--> iCloud
                 (SyncJournal)                        |
                                           SyncMergeCalculator
```

- `CloudSyncEngine` uses `CKSyncEngine` with the private database. SwiftData's own CloudKit sync is turned off.
- Wallets, transactions, recurring rules and categories sync. `BudgetSummary` and layout preferences do not.
- The newest `updatedAt` wins and replaces the whole record. A deletion is stored as a record too, so it has a time to compare.
- Automatic changes (generated payments, relinked categories) don't move `updatedAt`, so they never beat a user's change.
- `SyncStore` is split into its core, `+Records` (mapping) and `+Cleanup` (tidying after a fetch).
- A wallet deleted on one device is restored if another device holds transactions or rules for it.
- Deleting a rule also removes its unedited payments dated after the deletion.
- Signing out of iCloud or switching account removes the synced data from the device. Deleting the data from iCloud keeps the local copy, and the next change uploads all of it again.
- Changing a record's fields: add them to the payload in `SyncItem.swift` as optionals, so older versions can still be read.

### Import and export

Settings exports the selected wallet and imports into it.

- `WalletExportCalculator` builds three sheets: Transactions (raw data), By Category and Monthly Totals (the wallet's financial months). Excel gets all three, CSV only the raw data.
- `WalletImportCalculator` checks the whole file and builds a plan. `TransactionManager.importTransactions` saves it in one go. Its `Column` list defines the format for both directions, so update the instructions in `WalletImportView` with it.
- `Formatting/Spreadsheet/` reads and writes `.xlsx` and CSV, with no third-party package.
- On macOS the sandbox needs read and write access to user-selected files.

## 11. Testing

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
- Widget snapshot figures and the Add Transaction link

When adding or changing a rule:
1. Put the calculation or validation in a testable calculator/helper where practical.
2. Add focused tests for normal cases and boundary conditions.
3. For financial periods, cover start days near month-end and months with fewer days.
4. For money, include income, expenses, zero/invalid values and rounding/display cases where relevant.
5. For recurring generation, test duplicate prevention and checkpoint behaviour.
6. Use in-memory dependencies or the existing test support helpers for persistence tests.

Do not rely only on visual testing for financial calculations.

## 12. Suggested contribution workflow

1. Check the existing implementation before creating a new abstraction.
2. Identify whether the change belongs in a screen, widget, calculator, manager/repository or persistence service.
3. Keep changes within the responsible layer where possible.
4. Add or update tests for changed business rules.
5. Run the relevant test target in Xcode.
6. Build for the platform(s) affected by the change.
7. Check both compact and regular iOS layouts when shared UI is affected; also check macOS if the shared component is used there.
8. Keep the pull request focused and describe user-visible changes, architectural changes and tests performed.

## 13. Contribution notes

- Prefer small, cohesive pull requests.
- Preserve existing behaviour unless the change explicitly requires a behaviour change.
- Do not add dependencies for functionality already available in Swift, SwiftUI or the existing packages without a clear reason.
- Avoid force-unwrapping values that can fail based on user data or calendar boundaries.
- Keep names consistent with the existing domain language.
- Update this document when an architectural decision changes; update `README.md` when user-facing features change.
- Do not document planned behaviour as implemented behaviour.

## 14. Current implementation notes

These notes describe the code on the `iCloudSync` branch. They are intentionally specific:

- The current recurring generator creates eligible current-period occurrences and does not backfill every missed period.
- Recurring-rule editing is currently unsupported by `RecurringTransactionManager`; replacing a rule is the supported path.
- `TransactionHistoryView` uses an adaptive single-column / split presentation. On iOS it uses two panes when the Transactions content column is at least 680 points wide, in any orientation; narrower layouts keep the list full-width, open filters from a toolbar button and present details as a sheet. macOS always uses two panes. The width rule is `PlatformLayout.usesTwoPanes` in `Widgets/PlatformModifiers.swift`. Search is a field in `TransactionFilterPanel`.
- Both layouts keep the selected transaction ID rather than a SwiftData model reference. `TransactionDetailContent` observes the record with `@Query` and handles edit and delete for both the sheet and the panel.
- Transaction history periods are derived by `TransactionPeriodCalculator`. Monthly periods delegate to `BudgetPeriodCalculator`, keeping the wallet's configured start day consistent with dashboard financial periods. The filter supports All, Daily, Weekly, Monthly, Yearly and Custom scopes. All is unbounded; the spending breakdown uses the same selected date scope as the transaction list. All groups by the wallet's configured financial months, Daily is ungrouped, Weekly groups by day, Monthly groups by week ranges clipped to the wallet financial month, Yearly groups by month, and Custom has no date-group headers. Sorting by Largest removes the headers in every scope.
- `TransactionHistoryCalculator` applies the type, origin, text, multiple-category and sort filters to the active period, and the view calculates it once per update. The category chart ignores the category selection so other categories stay available. It reuses `DashboardCalculator.categoryTotals` and the interactive `SpendingBreakdownCard`: Transactions binds the card's tap callback to its multi-select filter, while Dashboard uses a local single selection that only updates the card total.
- Transactions store signed amounts; direction is inferred from the sign in budget calculations.
- Categories use a custom category ID with a legacy enum fallback.

Keep these notes current as the code evolves.
