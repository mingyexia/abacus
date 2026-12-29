# Abacus tech stack

Abacus will be a native macOS app for one person on one Mac. It should open from the Dock and work without a network connection. The priority is a small codebase that’s easy to maintain and whose financial results are easy to review.

These are decisions for the first version. The app and command-line tool have yet to be built. The [project intent](../intent/001-net-worth-fire-and-tax-planning.md) defines the financial workflows, and the [design system](design-system.md) defines their presentation.

## Technology choices

| Area | Choice | Reason |
| --- | --- | --- |
| Desktop app | Swift and SwiftUI | Native Mac windows, menus, keyboard navigation and forms in one language |
| Charts | Swift Charts | Display historical trends and account breakdowns within SwiftUI |
| Storage | SQLite through GRDB.swift | Query dated records, save related changes together and migrate existing databases |
| Calculations | Pure Swift functions | Verify results directly with fixed inputs, independent of the interface and database |
| Tax rules | Versioned JSON bundled with the app | Review changes by year and jurisdiction and run offline |
| Imports | CSV with a preview | Accept spreadsheet exports without depending on a particular spreadsheet app |
| Build and tests | Swift Package Manager and Swift Testing | Share code between the app, command-line tool and tests |

Use Swift Package Manager to resolve dependencies at build time. Keep all resources needed at runtime on the Mac. Abacus needs no web server, account connections, cloud API or runtime rule downloads.

## How the pieces fit together

- **Mac app** — Collect input, present previews and display results. Keep financial formulas out of views.
- **Command-line tool** — Expose backup and restore through the same operations the app menus use.
- **Storage and import code** — Read and write dated records, validate CSV rows, manage schema migrations and produce consistent backups. Keep SQL and file access here.
- **Calculation code** — Accept explicit inputs, including the date being evaluated and applicable rules. Return amounts, percentages and assessment states that the UI can format. Tests can call these functions without opening a database.

For example, a single-account update saves a dated balance. The storage code retrieves the latest balance for each account on or before that date. The calculation code totals those balances, and the view shows the result alongside each balance’s actual date.

## Financial records

Use integer cents for money, decimal arithmetic for rates and explicit rounding at the step each rule requires. Store calendar dates and spending months separately. Keep display formatting out of calculations.

| Record | Behavior to preserve |
| --- | --- |
| Imported history | Keep net worth, FIRE target and progress as recorded. Plot them directly, even if current formulas would yield different results. Leave account detail unavailable for those records. |
| Account balances | Keep each account’s history. Save a full snapshot in one transaction. A zero balance replaces the prior value as of its date. |
| Monthly spending | Combine imported and manually entered totals. Skip missing months, count recorded zeros and exclude the current month. Multiply the sum of the latest 12 eligible totals by 25. |
| FIRE progress | Use the entire net worth. Preserve percentages above 100%. |

Preview parsed dates and amounts before saving CSV data. Identify invalid rows and conflicts with existing records so the user can resolve them before committing the import.

## Updating tax rules

Start with separate 2026 federal and California rules for a single filer. Store values such as thresholds and rates in JSON. Keep the logic that applies them in Swift. Record the tax year, jurisdiction and official source for each rule.

For each jurisdiction, compare standard and allowed itemized deductions independently. The first version supports only SALT for itemization and counts only withholding toward payments. Return the projected balance and penalty assessment separately. Identify missing inputs when risk cannot be assessed.

When rules change, update the bundled data and any affected logic together. Include independently calculated examples just below, at and above changed thresholds. Report the inputs and expected and actual amounts so the owner can review the changes.

## Local storage and Dropbox backups

Keep the live database in the app’s local Application Support directory, outside synced folders. Offer **Back Up…** and **Restore…** in the app and equivalent Terminal commands. These examples show the planned interface using a local Dropbox folder. The actual folder is user-selected.

```sh
abacus backup "$HOME/Dropbox/Abacus"
abacus restore "$HOME/Dropbox/Abacus/2026-12-29.sqlite"
```

- **Backup** — Create a consistent, standalone SQLite snapshot with a dated filename. Preserve earlier backups, including those made on the same day. Report the completed file’s location.
- **Restore** — Check that the file is locally available, intact and compatible. Preserve the current database before replacement. If validation or replacement fails, keep the original data usable.

**Backups are unencrypted.** Anyone who can read the file can read its financial data. Dropbox may sync a copy off the Mac. Abacus only reads and writes local files and never signs in to Dropbox. A completed backup confirms a local write only.

## Verification

Follow the [testing guide](../../tests/README.md). Today, `make test` checks the six synthetic [JSON examples](../../tests/examples.json) with jq. The withholding cases supply projected tax, so they cannot validate tax rules or penalties.

When the first app code lands, keep `check-examples` and add `swift test` to `make test`. Configure [GitHub Actions](../../.github/workflows/tests.yml) to run the same command on macOS for the native targets. Exercise the production calculations against the JSON expectations and verify that a one-cent error fails the tests. Use synthetic CSV files and temporary databases to test imports, migrations, backup round trips and failed restores.
