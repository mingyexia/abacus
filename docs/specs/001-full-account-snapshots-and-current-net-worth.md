# Abacus · Full account snapshots and current net worth

Engineering specification for [issue #1](https://github.com/mingyexia/abacus/issues/1) · Baseline `dff5114` · No prerequisite issue

**Outcome** — One person can open Abacus on a Mac with networking disabled, record every account balance for one date, and return after a restart to the most recent dated total. The date, total and named accounts always describe the same committed snapshot.

## 1. Scope and authority

[Issue #1](https://github.com/mingyexia/abacus/issues/1) defines this delivery. Its link to Intent 001 predates a path change. Commit `dff5114` moved the file unchanged to [the current intent](../intent/001-net-worth-fire-and-tax-planning.md). No separate attachment named `intent.md` was available. This specification uses that verified brief for product context.

The [README](../../README.md) describes a planned product. There is no existing app, package, database, migration history or runtime to extend. Keep the reference checks and introduce the first working native feature. Follow the [technology decisions](../decisions/tech-stack.md), [Pacific design system](../decisions/design-system.md), [repository instructions](../../AGENTS.md) and [testing guide](../../tests/README.md). The owner confirmed the product decisions in §6. Technical choices beyond those sources are proposed implementation details.

| Requirement | Observable result | Verification |
| --- | --- | --- |
| R1 · Launch | One command builds and opens the current working tree for manual testing. A separately installed stable release remains available from the Dock. Each offers **Record Snapshot** on a clean offline launch. | T1, T8, T10 |
| R2 · Enter | One editor collects one date and the named accounts. Every known account requires a balance or a date-specific exclusion. All five types and repeated types work together. | T2, T3, T5, T9 |
| R3 · Save | Commit every row together. Replacing a saved date requires review and confirmation. Cancellation, validation errors and failed writes preserve the original. | T3, T4, T6 |
| R4 · Read | The dashboard leads with an exact dollar total, its date and the contributing accounts with balances. | T2, T5, T9 |
| R5 · Retain | A second date preserves the first. The greatest saved calendar date wins after save and offline relaunch, regardless of entry order. | T4, T5, T6 |
| R6 · Protect | Runtime data and calculations stay on the Mac. Tests use synthetic inputs. No tax figures appear here. | T7, T8, T9 |

**Delivery boundary.** Include account creation within the editor, full snapshots, current dashboard and persistence. Preserve the records needed for [history charts in #2](https://github.com/mingyexia/abacus/issues/2) and [individual updates in #3](https://github.com/mingyexia/abacus/issues/3). Defer those interfaces, type breakdowns, CSV, spending, FIRE, tax planning, backup and restore menus and the CLI. Keep future tax results exclusively in Tax Planning. There are no transactions, holdings, institution connections or cloud integrations. Do not create placeholder features or collect data for later issues.

## 2. User experience

### Testing a branch and running stable releases

Keep two independently launchable Mac apps. Use the same SwiftUI code and calculation logic for both. The following commands and paths are proposed for implementation.

| Workflow | Launch and update | Where data belongs |
| --- | --- | --- |
| **Abacus Dev** | From the checkout root, run `make dev`. Incrementally build Debug from the current working tree, including uncommitted edits, and open `build/Debug/Abacus Dev.app` by its exact path. | Separate local test database with synthetic balances. Reuse it between launches and branch switches. |
| **Abacus** | Run `make release` at the selected release revision to produce a signed `build/Release/Abacus.app`. Manually copy it to `~/Applications/Abacus.app` and pin that installed copy to the Dock. | Persistent local database for everyday use, retained across stable upgrades. |

- **Fast iteration.** Reuse cached build results. Dev launch requires no commit, release build, installation or full test run. If Dev is running, request a normal quit and respect unsaved edits before replacing the running build. If quit is cancelled or the build fails, report that outcome and do not launch an older binary. Never quit or replace stable as part of this command.
- **Visible identity.** Give Dev a distinct Dock icon badge and a persistent “Abacus Dev” window title. Show the branch and short commit in Dev’s About panel, with a marker for local changes. Show the release version and build number in stable. Both apps can run together.
- **Deliberate upgrades.** Building a release only stages the bundle. Quit stable before manually replacing the installed app. Branch switches, build cleanup and failed builds leave the installed copy and its data alone. Stable opens offline even if the checkout is absent.

### Opening and returning

1. Open the local store and run pending migrations before selecting a screen. During loading, show progress. Only a successful read with no snapshots may show the empty state.
2. Open **Dashboard** in the native sidebar. With no history, show “Record your first snapshot” and “Choose a date and enter your account balances to see your net worth.” Offer **Record Snapshot** immediately. Cancelling returns here. Never represent missing history as $0.00.
3. With history, show the latest summary and **Record Snapshot**. An **Accounts** sidebar destination can reopen the same balance table and action. Keep the contributing rows on Dashboard even when Accounts is available.
4. If opening, migrating or reading fails, show “Couldn’t open your saved balances” with **Retry**. Preserve the file. Never create an empty replacement, present stale figures as current or invite a first save while the store is unreadable.

### Recording a snapshot

Use one resizable sheet with a date picker, scrollable table and fixed action area. Keep the date, field errors and Save reachable within this sheet. No wizard or account setup prerequisite.

| Control | Behavior |
| --- | --- |
| Snapshot date | Default to local today. Choose once for all rows. Show the selected date in the sheet heading. |
| Account | Start with one blank row on first use. Add named accounts inline. Reuse saved account identities on subsequent visits. Suggest nicknames, never ask for account numbers. |
| Type | Native picker with Checking, Savings, 401(k), Taxable brokerage and Employer brokerage. Any combination is valid, including two savings accounts and no checking account. |
| Balance (USD) | Right-align, show cents, retain partially typed text during editing and format valid values on blur. Blank remains blank. An explicit zero counts. |
| Last updated | Show each existing account’s actual last saved balance date at or before the selected day. Show “No prior balance” when absent. Keep prior balances separate from editable values. |
| Actions | **Add Account**, **Cancel**, **Save Snapshot**. Remove accidental new rows before save. Cancel or Escape with edits offers **Keep Editing** and **Discard Changes**. Never save automatically. |

**Accounts on each date.** Show every known account on every date, including accounts first recorded later. For a new date, start all balances blank. Each account needs a balance or an explicit **Doesn’t apply on this date** selection. Keep excluded rows visible, disable the balance field and omit them from the total. A zero balance remains an included observation. Require at least one included account. Changing the date keeps the draft editable without prompting or writing. Preserve newly added accounts, partially typed amounts and explicit inclusion edits. Refresh last-update dates and use the destination date’s values for untouched rows. Never copy untouched saved balances or exclusions to a new date.

**Validation and feedback.** Scroll the focused field into view. Command-S and **Save Snapshot** invoke the same validation. On error, keep the draft, show the error count, focus the first invalid field and give a specific inline correction such as “Enter a balance, type 0 or select Doesn’t apply on this date.” Prevent repeat submits during the write. Disable dismissal while the commit is in progress.

**Correcting a saved date.** Selecting an existing date loads that day’s saved amounts and marks other known accounts as not applicable before applying unsaved edits. Use that date’s saved snapshot as the comparison baseline. Allow changes to both amounts and inclusion. Label the action **Review Changes**. If nothing changed, skip the write. Otherwise show the date, added and removed accounts, before and after amounts for each changed balance, and both totals even if equal. Warn that replacing the snapshot discards its previous values. **Keep Editing** or Escape returns to the draft. Only **Replace Snapshot** confirms the reviewed changes. Command-S cannot bypass review.

After commit, close the sheet and reload the latest snapshot. For an older entry, show both dates, for example “Saved January 31. Your dashboard still shows March 31.” A failed transaction keeps the draft for retry. If commit succeeded but refresh failed, say “Snapshot saved. Couldn’t refresh the dashboard.” Retry the read only. If the commit outcome is uncertain, check the saved snapshot ID before offering another write.

### Dashboard composition

Example using synthetic data, in reading order from the top of the content pane.

```text
Dashboard                                      [Record Snapshot]

Net worth
$4,751.25                                      As of May 31, 2026

Account           Type                 Balance       Last updated
Everyday          Checking           $1,250.50       May 31, 2026
Reserve           Savings            $3,000.75       May 31, 2026
Travel            Savings              $500.00       May 31, 2026
```

Use one prominent metric card with the date beside or beneath the value, followed immediately by the full account table. Keep all rows available by scrolling. Preserve signs, separators and cents. Do not abbreviate amounts or hide accounts behind a drill-down. Future FIRE cards can share the first row when those measures exist.

### Pacific and accessibility

Use SwiftUI, San Francisco, tabular figures and SF Symbols with text or accessible names. Reuse `MetricCard`, `MoneyField` and `BalanceTable` across screens. Define named sRGB assets once. Follow system appearance and native control, selection and focus colors.

| Asset | Light | Dark |
| --- | --- | --- |
| Net worth | `#1764EB` | `#70ADFF` |
| Canvas | `#F6F8FC` | `#13151B` |
| Card | `#FFFFFF` | `#1D2028` |
| Primary text | `#182130` | `#F5F6FD` |
| Secondary text | `#536074` | `#B5BFD1` |
| Divider | `#E1E6ED` | `#383D49` |

Mix net-worth blue into the card base at 8% for the surface and 23% for the border. Mix 77% blue with 23% primary text for the large semibold total. Use primary text for small labels, secondary for dates. Use 12 pt corners, 16 pt padding and 12–16 pt gaps. Reserve orange and teal for future FIRE measures. Warnings use an icon and explanatory text.

- At narrow widths, stack the card contents and reflow rows into labeled fields before truncating any figure. Maintain reading order and visible focus. Support larger system text.
- VoiceOver and full keyboard navigation are outside the acceptance criteria. Keep standard shortcuts and native control behavior.
- Use [Apple accessibility guidance](https://developer.apple.com/design/human-interface-guidelines/accessibility) and [WCAG contrast guidance](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html) as review criteria. Target at least 4.5:1 for ordinary text and 3:1 for large text. The specified total on the tinted card gives approximately 6.07:1 light and 7.42:1 dark using rounded 8-bit sRGB blends. Verify rendered colors with Increase Contrast on and off. Fall back to primary text if a combination fails.

## 3. Domain contract

The owner confirmed the date range, nickname uniqueness, signed USD balances and same-day correction behavior. The following rules specify how to implement them.

- **Date.** Use a validated Gregorian calendar day, stored as fixed-width `YYYY-MM-DD`. Supply local today explicitly. Accept today and past dates at any interval. Reject impossible or future dates. Changing time zone must never reinterpret a stored day.
- **Identity.** Assign stable UUIDs independent of display names and types. Require at least one included account, one row per known ID and a selected supported type. Trim names, reject empty or multiline names and require distinct nicknames after Unicode normalization and case folding. Offer the existing account on a match. Keep saved names and types fixed for this issue.
- **Money.** Use USD and signed 64-bit integer cents. Accept a leading minus, digits and an optional locale decimal separator with one or two fractional digits. Show an example for the active locale. Use ungrouped entry and localized currency display. Reject ambiguous separators, exponents, excess precision, missing digits and overflow. Never round invalid input, convert through binary floating point or treat missing input as zero.
- **Same date.** The owner chose one snapshot per calendar day with confirmed replacement. Keep the date unique. A correction replaces the complete membership and balances for that day alone. Do not retain superseded revisions.

### Net worth

Provide one pure Swift operation `netWorth(asOf:balances:)` taking a calendar day and dated account balances. Return selected rows and total cents, an explicit empty state or a typed error. For each account ID, select its latest row on or before the day. Ignore later rows, retain zero, include every type and sum once per ID. Reject duplicate observations for the same ID and day. Accumulate exactly in a sufficiently wide decimal accumulator with checked narrowing to cents. Reject an out-of-range total without committing. Format only in the UI.

For issue #1, select the greatest saved snapshot date and feed **only its complete membership and rows** into that operation. An earlier snapshot cannot contribute an extra account to a later complete one. Never sum history or choose by insertion time. Use the same function to validate the draft. Preserve the general as-of behavior for the mixed-date reference tests and #3. Future individual updates will need to use the most recent complete roster as a baseline and reconcile later changes up to the requested day.

## 4. Integration and persistence

Proposed source layout, with dependencies pointing from the app to storage and domain, and from storage to domain.

| Location | Responsibility |
| --- | --- |
| `Package.swift`, `Package.resolved` | Swift Package Manager targets and a reviewed GRDB.swift version pinned for reproducible builds. |
| `Sources/AbacusCore/` | Calendar day, account types, money, draft invariants, as-of calculation, typed validation errors. No files, SQL, UI or implicit clock. |
| `Sources/AbacusStore/` | GRDB database queue, migrations, bound queries, roster reads, transactional save and latest snapshot read. Inject database location for tests. |
| `Sources/AbacusApp/` | SwiftUI entry point, sidebar, dashboard, editor, reusable views, locale formatting and presentation state. Run database work off the main actor. |
| `tests/AbacusCoreTests/`, `tests/AbacusStoreTests/` | Swift Testing suites with synthetic examples and isolated temporary stores. Set explicit SwiftPM test paths in the existing lowercase directory to avoid case collisions on macOS. |
| `README.md`, `Makefile`, `.github/workflows/tests.yml` | Tested build and launch instructions, offline verification, package tests and macOS CI. |

### Initial schema

Create a versioned GRDB migration in local Application Support. Give stable and Dev distinct, persistent bundle identifiers, sandbox containers and preference domains. Derive the store location from the build identity before opening or migrating SQLite. Keep the same identifier and path for each app across its upgrades. Never share, copy, migrate or fall back to the other app’s database or sidecars. A new store starts empty. If a branch cannot read a newer Dev schema, report the incompatibility without modifying either store.

| Table | Columns and integrity |
| --- | --- |
| `account` | `id TEXT PRIMARY KEY NOT NULL`, `name TEXT NOT NULL`, `name_key TEXT NOT NULL UNIQUE`, `kind TEXT NOT NULL` constrained to the five stable codes `checking`, `savings`, `401k`, `taxable_brokerage`, `employer_brokerage`. |
| `snapshot` | `id TEXT PRIMARY KEY NOT NULL`, `day TEXT NOT NULL UNIQUE` in canonical format, `account_count INTEGER NOT NULL CHECK (account_count > 0)` for completeness checks. The day index supports latest and prior lookups. |
| `balance` | `snapshot_id TEXT NOT NULL` references `snapshot.id`, `account_id TEXT NOT NULL` references `account.id`, `cents INTEGER NOT NULL` with integer storage enforced. Primary key on the pair. Index `(account_id, snapshot_id)` for history. |

Enable [SQLite foreign keys](https://www.sqlite.org/foreignkeys.html) on every connection. Bind parameters. Preserve referenced rows. Do not persist a second mutable total. Account membership for a day is exactly the balance rows for that snapshot.

### Save and read protocol

1. Require an inclusion decision for every known account, then validate every included row and the sum. Assign each new save a fresh snapshot ID, including replacements. Keep new accounts in memory until save. Bind confirmation to the exact draft and the ID of the saved snapshot reviewed.
2. In one serialized [SQLite transaction](https://www.sqlite.org/lang_transaction.html), recheck the day, account identities and name conflicts. If another save added accounts since the editor loaded, abort the transaction and return to the editor for the extra balances or exclusions. A new day must still be empty. A replacement must still match the reviewed ID. On mismatch, abort the transaction, preserve the draft, reload the comparison and require fresh confirmation. For a confirmed match, remove only that snapshot’s balances and header. Insert new accounts, the new header and all balances. Verify the balance count equals the validated roster size, including zeros. Roll back the entire transaction on failure, restoring the original and removing any new accounts.
3. Publish success only after commit. Re-read from disk using one consistent read for header and rows. Order headers by `day DESC LIMIT 1`, then load the selected ID’s balances joined to accounts in stable name and ID order. Treat a mismatch with `account_count` or malformed data as an error. Derive the total from the returned rows.
4. Use the same read on launch. Ignore stale asynchronous responses after a newer save. Store neither the current amount nor a “latest” pointer in preferences. A forced quit must leave either the prior state or a complete new snapshot.

## 5. Privacy and offline operation

The intent and technology decision require local execution. The owner confirmed that the live database must stay local and that every export requires manual consent. The engineering controls below implement those boundaries.

- Ship the app and runtime resources together. No network calls, remote assets, accounts, analytics, crash uploads, update checks, runtime dependency resolution or cloud SDKs. A first build may fetch packages. Document that distinction and demonstrate cold launch of the built app while disconnected.
- Prefer a sandboxed macOS app bundle with neither [outgoing](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.network.client) nor [incoming](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.network.server) network entitlement. Apply and verify signing and entitlements on the launchable artifact. Keep the database and SQLite sidecars in its [local container](https://developer.apple.com/documentation/security/accessing-files-from-the-macos-app-sandbox), outside synced folders. Restrict the directory and files to the current user.
- Collect only nicknames, account types, dates and totals. Keep drafts in memory. Avoid sensitive values in preferences, window restoration, logs, error descriptions, SQL traces, analytics and CI artifacts. Emit operation and error category only. Keep databases, sidecars, local exports and build products out of version control.
- The owner does not require application-level encryption. Use ordinary SQLite for the live store and unencrypted files for future exports. Anyone with file access can inspect the balances. Local storage does not protect against a compromised user session, privileged access or external system backups. No keys, credentials or real financial examples belong in this repository.

### Future export consent

Issue #1 has no export path. Apply the following owner decision when backup or other export functionality ships, including Terminal commands.

1. Require a user-initiated action for each export. Never export during launch, save, shutdown, on a schedule or under a remembered approval. Never place the live store in the export folder.
2. Before writing, show what will be copied and the exact destination. Display “This file is unencrypted. Anyone with access can read your financial data. Dropbox or another service may sync it off this Mac.” Warn even when Abacus cannot detect sync software. A changed destination requires fresh consent.
3. Offer **Cancel** and **Export**. The CLI must also ask for explicit confirmation and abort without it. Until confirmed, create no export file or temporary financial copy in the destination. Cancellation or refusal leaves the live store untouched.
4. Report the completed local file path only after a successful write. Abacus must never contact a sync provider or claim that a file has synced. Test cancel, repeat export, changed destination and absent CLI confirmation with synthetic data.

## 6. Conflicts, limits and decisions

The owner confirmed that the repository and these interview decisions define the applicable brand, security and UX requirements. No unresolved policy conflict blocks issue #1. The local-only constraint applies to the live store and Abacus’s own activity. A user-authorized export can subsequently be synced by other software.

| Concern | Resolution and owner |
| --- | --- |
| Local database and manual exports | The owner permits a copy to leave the live store only through a manual export with informed consent each time. Abacus never initiates sync. An external service may copy an exported file, so promising every exported copy stays local would be misleading. See §5. |
| Live data confidentiality | The owner accepts unencrypted storage and exports. File permissions limit local access. Anyone who obtains a readable copy can see its contents. Confirming a manual export does not give Abacus control over subsequent copying by other software. |
| Dashboard layout | The full design shows three metrics and charts. Issue #1 requires accounts at the top and has no FIRE inputs. Ship one card and adjacent account detail. Design should recheck top-of-dashboard access as later cards and charts arrive. |
| Accuracy versus entering a balance once | For new snapshots, reuse account identities, leave balances blank and require an explicit balance per included row. Showing an old value as a new observation could silently misstate net worth. The user remains responsible for confirming the roster. |
| Same-day corrections | Confirmed by the owner. Show a comparison and require confirmation before replacement. History across dates remains intact. There is no undo history for superseded values. |
| Account inclusion | Confirmed by the owner. Show all known accounts every time. An explicit exclusion affects only the selected date. |
| Input conventions | Confirmed by the owner. Allow today and earlier dates, require distinct account nicknames even within a type, and accept USD balances including negatives and zero. |
| Launch and data isolation | The owner wants fast branch testing alongside an independently installed stable release. The proposed default is a shared Dev store across branches, isolated from stable. A branch that upgrades the Dev schema may leave older branches unable to open the test data. |
| Offline use versus build tooling | Package resolution and CI may require connectivity. Supply a built, locally launchable app. If building from a clean checkout offline also becomes necessary, provide a reviewed dependency cache or vendoring plan. |
| Sandbox versus future Terminal access | The future CLI must reach the same store without moving it to a synced or broadly accessible directory. Prototype shared, authorized access and test restore with the app closed before adding those commands. No CLI access is needed for #1. |

## 7. Delivery and verification

### Implementation sequence

1. **Bootstrap.** Add the package, SwiftUI app bundle target or host project, separate Dev and stable build configurations, distinct bundle IDs, local signing and shared Xcode schemes. Record the tested minimum macOS, Xcode and Swift versions. Add the core suite, CI and production fixture adapter in this first change. Keep GRDB confined to storage.
2. **Persist.** Implement the domain contract, initial migration, transactional repository, error mapping and reopen tests. Use temporary databases for tests and inject today. Verify on a case-sensitive checkout as well as a typical Mac.
3. **Connect the UI.** Implement the empty state, snapshot editor, validation, save, latest dashboard and recovery paths. Exercise narrow and wide windows in both appearances. Verify the displayed total always matches its rows.
4. **Deliver.** Implement and verify `make dev` and `make release` as described in §2. Document the one-command testing loop first in the README, then stable installation, Dock launch and manual upgrades. Include prerequisites, initial dependency downloads, appearance and data location of each app, and expected first screen. Ignore build products in Git. Update the README’s coverage and “no app” statements.

### Acceptance matrix

Use only synthetic data. Compute expected cents independently of production code. Exercise UI behaviors manually on the built Mac app where a native test harness is unavailable. Record OS, build, steps and results for release review.

| ID | Exercise | Required evidence |
| --- | --- | --- |
| T1 · Launch | Follow README on a clean Mac profile. Disconnect before first launch. Cancel the offer, reopen it and quit without saving. | No login or connection prompt. Dashboard offers **Record Snapshot** on each empty launch. No fabricated total or persisted drafts. |
| T2 · Complete entry | Save May 31, 2026 using Everyday Checking $1,250.50, Reserve Savings $3,000.75 and Travel Savings $500.00. In a separate run add 401(k) $100.00, Taxable brokerage $0.00 and Employer brokerage −$0.01. | Three distinct rows total 125050 + 300075 + 50000 = 475125 cents. Six rows total 485124 cents. Each date, name, type, balance and total is visible. |
| T3 · Validation | Try no rows, all rows excluded, repeated ID, blank or duplicate nickname, missing type, blank amount, invalid grouping, fractional cents, overflow, impossible and future dates. Make only the last row invalid. Correct it and save. | Specific field feedback, focus and preserved draft. No partial account, header or balance writes. Corrected draft commits once. |
| T3a · Change date | Type a partial balance, add a second account, change dates with the calendar, continue editing and select a saved date. | No discard prompt or crash. Edits remain visible and editable. Review compares against the selected day. No write occurs before submission. |
| T4 · Atomicity | Inject a failure after inserting a new account and one balance, then fail at commit. Test a locked or unwritable store, a double submit and an interrupted write. Reopen the file each time. | Each failed write leaves prior rows and total unchanged. No orphan accounts or partial snapshot. Repeated submission commits at most once. Interrupted writes recover to one complete state. |
| T5 · Order | Save March 31 at $325.00 then January 31 at $300.00. Relaunch offline. Repeat in forward order. Include one account only in January and another only in March. Check that both are visible when reopening either date. Save April 30 at $0.00. | January and March remain independently readable with their own rosters. March wins both orders and excludes January-only rows. Missing decisions block save. Exclusions remain distinct from zero. April becomes current and displays $0.00 after restart. |
| T6 · Corrections and recovery | Edit January from $300.00 to $310.00 with March at $325.00. Cancel, fail mid-replacement, try a stale confirmation, then confirm successfully. Repeat with offsetting edits and an unchanged total. Simulate migration, open and refresh failures and a time zone change. | Show each change. Cancel and rollback preserve $300.00. A stale review requires new confirmation. Success leaves one January snapshot at $310.00 and March current at $325.00 after restart. No reset on open failure or duplicate write on read retry. Stored days remain unchanged. |
| T7 · Calculation | Run both JSON net-worth cases and further boundary tests below through production Swift. | Compare exact cents and case IDs. A deliberately introduced one-cent error fails the suite. Restore the correct code and rerun. |
| T8 · Offline and privacy | Inspect the built app’s entitlements, local file paths, permissions, diagnostics and process network activity. Exercise first launch, write, quit and relaunch with network disabled, then observe a run with connectivity available. | No automatic exports, attempted app network traffic, remote dependencies, financial values in logs or user data outside the designated store. A disconnected pass alone cannot prove absence of network attempts. |
| T9 · Usability | Complete entry, date-specific exclusions and replacement review using the on-screen controls. Check light, dark, Increase Contrast, narrow and wide layouts, many rows, long labels and large negative amounts. | Focus remains visible. Errors are visible and actionable. Totals and dates are legible without color. Signs and cents remain visible. No tax results or inactive future screens. |
| T10 · Side-by-side launch | On a disposable profile install stable with a synthetic $300 snapshot. Leave it running. Make a visible uncommitted change and run `make dev`. Save $125 in Dev. Change the branch and relaunch Dev. Try a failed build and an incompatible Dev schema. Remove build outputs, relaunch stable offline, then manually upgrade it. | The new Dev code appears with a distinct name and badge. Dev starts empty and reuses its own data on compatible branches. Failures never launch stale code or touch stable. The installed app stays at its original version until manual upgrade and retains $300 throughout. |

### Automated test contract

- Retain `check-examples` in the [Makefile](../../Makefile). From the first app change onward, `make test` must also run `swift test` and build the native host if it is outside SwiftPM. Update the coverage message. Move the current Ubuntu job in [GitHub Actions](../../.github/workflows/tests.yml) to a compatible macOS runner, check Xcode, Swift and jq availability, and run the same root command on pushes, pull requests and manual dispatches. Preserve read-only permissions. Build both configurations in CI without opening an app, installing a release or using private signing credentials. Assert distinct bundle IDs and test that injected Dev and stable store roots resolve to separate files. Only the requested store may be migrated.
- Load [tests/examples.json](../../tests/examples.json) directly in Swift Testing. Filter by `calculation == "net_worth"`, require a nonempty match and exercise both existing IDs. Map fixture account strings to stable identities. Compare production output to stored `expected.net_worth_cents` and report the case ID, expected and actual values. Never obtain expectations from jq at runtime.
- For `latest-balance-per-account-on-or-before-date`, the June row is too late and the January checking balance is superseded. The selected May, February and December rows sum to 475125 cents. For `zero-replaces-previous-balance`, January 1 contributes 0 cents, replacing 10000, and January 2 is too late. These mixed-date inputs test the calculation directly. T2 independently tests a same-day full snapshot.
- Add boundary cases for dates before all observations, leap day, shuffled rows, exact date inclusion, one cent below and above zero, all zeros, a negative total, signed 64-bit endpoints and sums one cent beyond each endpoint. A maximum plus one minus one must still equal the maximum regardless of order. Verify locale entry and invalid extra digits.
- Run migration, rollback, confirmed replacement, stale confirmation, backdate, reopen and read-failure tests against temporary on-disk SQLite databases. For future defects, reproduce the failure in a test first and retain it as a regression case.

**Baseline coverage.** Today `make test` runs [the independent jq checker](../../tests/check-examples.jq) over six synthetic examples. Two cover net worth, two FIRE and two withholding. They do not exercise an app, SQLite, user interface, networking, tax rules or penalties. Issue #1 is complete only after the implemented requirements pass the matrix and the documented local launch has been demonstrated.
