# notSimpleWallet

A native SwiftUI wallet and budget app for iOS and macOS.

notSimpleWallet brings wallets, transactions, recurring payments, categories and budget tracking into one place. It is built around each wallet's own currency and financial month, so the numbers you see follow the way you actually manage your money.

## Features

### Multiple wallets
- Create and manage separate wallets.
- Set a currency, budget amount and financial-period start day for each wallet.
- Choose a default wallet and switch between wallets.

### Transactions
- Record both income and expenses.
- Add one-off transactions or create recurring rules.
- Categorise transactions with custom categories, colours and SF Symbols.
- Review transaction history, inspect individual transactions, edit them or delete them.
- Search and organise transactions by wallet and financial period.

### Recurring transactions
- Set up recurring transaction rules using supported frequencies.
- Generate occurrences as regular wallet transactions.
- Keep generated transaction history separate from the rule that created it, so a rule can be changed or removed without erasing past entries.

### Budgets and spending insights
- Track the budget for each wallet's current financial period.
- See expenses, income, net spending and remaining budget.
- Explore spending by category with a visual breakdown.
- Review recent transactions from the dashboard.

### Widget
- See what is left of your default wallet's budget, with a progress bar. The medium and large sizes also show the amount used.
- Large widgets for spending by category and recent transactions.
- Tap anywhere on a widget to add a transaction.

### Financial periods that match your wallet
A wallet's financial month does not have to start on the first day of the calendar month. Set a period start day and the app calculates the matching period for budget tracking and summaries.

For example, a wallet configured to start on the 15th uses periods running from the 15th of one month through the 14th of the next. The start day is adjusted when a month has fewer days.

### Designed for Apple platforms
- Native SwiftUI interface.
- Adaptive iOS layouts for compact and regular screen sizes.
- A split navigation experience on iPad and when a Duo-style device is open.
- A conventional collapsible sidebar on macOS.

## Supported currencies

The current currency model includes:

- GBP — British Pound
- EUR — Euro
- USD — US Dollar
- INR — Indian Rupee

## Screens

The app is organised around four main areas:

| Screen | What it does |
| --- | --- |
| **Dashboard** | Current-period budget overview, spending breakdown and recent transactions. |
| **Transactions** | Browse, add, inspect and manage wallet transactions. |
| **Recurring Transactions** | Manage the rules that produce recurring transaction entries. |
| **Budgets** | Review budget figures and financial-period information. |

## Technology

- **Swift**
- **SwiftUI**
- **SwiftData**
- **Swift Charts**
- **Xcode**

Data is stored locally using SwiftData. The app does not require an account or a remote backend for its core wallet and transaction features.

## Getting started

1. Clone the repository.
2. Open `notSimpleWallet.xcodeproj` in Xcode.
3. Select the `notSimpleWallet` scheme.
4. Choose an iOS or macOS destination supported by the project.
5. Build and run.

The project uses Swift Package Manager for its package dependencies. Xcode will resolve the packages from the project configuration when needed.

## Project structure

The source is grouped by responsibility:

```text
notSimpleWallet/
├── App/             # App entry point, dependency container and root view
├── Navigation/      # App router and navigation state
├── Screens/         # Feature screens and platform-specific layouts
├── Widgets/         # Reusable UI components
├── Calculators/     # Pure calculations and validation
├── Formatting/      # Money, colour and display formatting
├── Models/          # SwiftData models and plain value types
└── Persistence/
    ├── Repositories/ # Managers that read and write stored data
    ├── Cache/        # Budget summary cache and invalidation
    └── Services/     # Budget calculation and recurring generation
```

For architecture, data flow, testing guidance and contribution conventions, see [README_DEV.md](README_DEV.md).

## Status

notSimpleWallet is under active development. Features and internal APIs may evolve as the app is refined.

## Contributing

Contributions, bug reports and thoughtful feature suggestions are welcome. Please read [README_DEV.md](README_DEV.md) before making code changes so new work follows the project's architecture and platform conventions.

## License

No licence has been added to this repository yet. Unless and until a licence is included, standard copyright restrictions apply and reuse or redistribution is not automatically permitted.

## Import and export

From Settings, export a wallet to Excel (with category and monthly totals) or CSV, and import transactions from either.
