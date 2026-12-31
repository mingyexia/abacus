# Abacus

Abacus is a native Mac app for recording account balances and tracking net worth over time offline.

## Run the current checkout

From the repository root, run `make dev`. This builds and opens **Abacus Dev** from the working tree, including uncommitted changes. You’ll see a DEV badge, the Abacus Dev window title and a **Record Snapshot** button. About Abacus Dev shows the branch, revision and local-change indicator.

Use macOS 15 or later with Git, Make and a Swift 6.1 toolchain. Tested on macOS 15.6.1 with Apple Command Line Tools, Swift 6.1.2 and the macOS 15.5 SDK. A clean build needs network access to fetch the pinned GRDB package. The built app runs independently of the checkout and network.

Use only synthetic data in Dev. Run `make dev` again after editing. It requests a normal quit and stops if Dev stays open for 30 seconds. A cancelled quit or failed build leaves the stable app alone. Dev keeps its own data across branch switches. An older branch may refuse to open a newer database. Return to the compatible branch to reopen it.

## Record a snapshot

1. Choose **Record Snapshot** (⌘N). Select today or an earlier date. Enter nicknames, account types and USD amounts without thousands separators. Use **Add Account** for additional rows.
   You can change the date while editing. New accounts and edited rows stay in the draft. Untouched rows reflect the selected date. Nothing is saved by changing the date.
2. Choose **Save Snapshot** (⌘S). The dashboard shows the total, date and all contributing balances. For a quick check, enter $1,250.50 in checking and $3,000.75 and $500.00 in two savings accounts. Expect $4,751.25.
3. On each new date, enter every balance or explicitly exclude the account for that day. Zero is a recorded balance. Previous amounts never carry forward.
4. To correct a date, select it, edit the saved entries, choose **Review Changes**, then **Replace Snapshot**. This permanently replaces that day’s values. Other dates remain intact. The latest calendar date always supplies the dashboard, even after a backdated save.

For an offline check, quit Dev, disconnect networking and run `open "build/Debug/Abacus Dev.app"`. Confirm the same date, accounts and total after relaunch.

## Compare saved snapshots

The dashboard plots saved net worth totals by date. To see an exact amount, click near a point or choose its date from the menu above the chart. A single snapshot appears as one point. Backdated entries appear where they belong in the chart, and corrections update the point for that date.

## Copy text

Select text in the dashboard, editor or review screen and press ⌘C. For button labels, sidebar items, checkboxes or the current date and account type, right-click and choose **Copy**. Copying uses the macOS clipboard and leaves the snapshot unchanged.

## Install a stable build

Run `make release` at your selected revision. It stages a locally signed **Abacus.app** in `build/Release/`. Copy it to `~/Applications/` in Finder and drag that installed copy to the Dock. For an upgrade, quit stable and manually replace the installed copy. Neither building nor testing installs a release. These ad hoc signed bundles are for local use.

Both apps use the macOS App Sandbox without network entitlements. Each keeps an unencrypted SQLite file inside its own container at `~/Library/Containers/<id>/Data/Library/Application Support/<id>/balances.sqlite`. The identifiers are `com.mingyexia.abacus.dev` and `com.mingyexia.abacus`. Anyone with file access can read balances. Keep these files out of synced folders. There is no export or restore feature yet.

## Planned work

Individual updates, CSV imports, spending, FIRE progress, tax planning and backups are future work.

## Documentation

[`docs/intent/`](docs/intent/) describes what Abacus should do and why. Give each new brief the next number and a short description, such as `002-short-description.md`.

- [001 — Net worth, FIRE, and tax planning](docs/intent/001-net-worth-fire-and-tax-planning.md) — The problem, intended workflows and first-version constraints.

[`docs/decisions/`](docs/decisions/) records technical and design choices, their rationale and tradeoffs. Name each document after its topic.

- [Tech stack](docs/decisions/tech-stack.md) — Native macOS app, calculations, storage, backups and testing.
- [Design system](docs/decisions/design-system.md) — Pacific colors, dashboard layout, charts and keyboard-friendly data entry.

- [Full account snapshots and current net worth](docs/specs/001-full-account-snapshots-and-current-net-worth.md) — Issue #1 requirements, design and acceptance checks.

## Automated tests

Run `make test` with the build tools above and [jq](https://jqlang.org/). It checks six synthetic JSON examples, exercises both net-worth examples against production Swift, runs validation and temporary SQLite tests, and builds and verifies both signed bundles without launching them.

Before handoff, run `make verify` in a logged-in Mac desktop session. [macOS CI](.github/workflows/tests.yml) runs the same command. It adds native interactions, a quit and relaunch, and 24 screenshots from an isolated, synthetic test build. Open the printed report and inspect the screenshots and diagnostic logs.

FIRE and withholding currently have reference checks only. See the [testing guide](tests/README.md) for coverage and manual verification.

## License

[MIT](LICENSE)
