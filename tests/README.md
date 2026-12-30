# Testing Abacus

Run `make test` from the repository root. The [example checker](check-examples.jq) recalculates each result from the inputs and fails on a mismatch. It uses only synthetic data from [examples.json](examples.json).

## Current coverage

Swift Testing loads both net-worth fixtures directly and checks integer-cent calculations, dates, locale input, account identities and range boundaries. Editor tests cover blank new dates, explicit exclusions, validation order and changes that leave totals equal. Temporary SQLite databases cover migrations, rollback, failed reads, locked writes, duplicate and stale saves, backdating, replacement, restart and Dev/stable isolation. Run `swift test --filter productionExamples` to isolate the fixture adapter.

`make test` also builds Debug and Release under `build/Check/`, verifies signatures, sandbox entitlements and bundle identifiers, and never launches either app. The first build may download packages. Keep `check-examples` independent of Swift. When adding calculations, load matching JSON cases directly, require at least one match and report IDs and expected and actual values. Verify that a one-cent production error fails the suite and restore the calculation.

## Manual checks

Follow the [acceptance matrix](../docs/specs/001-full-account-snapshots-and-current-net-worth.md#7-delivery-and-verification) using synthetic data. Record macOS version, build, steps and outcomes. Start with `make dev`. For a clean profile or stable upgrade test use a disposable macOS account. Never use a personal database for destructive testing.

Check disconnected cold launch, save and restart, backdated entries, correction review, cancellation, quitting while editing and recovery from interruption. Inspect permissions and network activity during a connected run as well. Check entry using the on-screen controls. Try long labels, signed amounts, both appearances, Increase Contrast and resizing. Verify Dev and an installed stable build side by side. These interactive checks are outside the automated suite.

## Adding cases

- **Bug fixes** — Reproduce the bug with a failing test first. Keep the case after the fix. For import or persistence bugs, exercise the affected workflow with synthetic files or a temporary database.
- **Calculations** — Use fixed dates and integer cents. Compute expected values independently and include boundary cases. For example, the FIRE case with a missing June counts ten $100 months, one $200.04 month and one $0 month. That gives $1,200.04 in spending and a $30,001 target. A net worth of $15,000.50 reaches 50%.
- **Tax rules** — Record the tax year, jurisdiction and official source for each rule. Check amounts just below, at and above thresholds. Test balance due, penalty risk and missing inputs separately.

Keep real account balances, tax documents and spreadsheet exports out of the repo and CI logs.
