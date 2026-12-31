# Testing Abacus

## Run from a clean checkout

Use a logged-in, unlocked macOS 15 desktop with Apple Command Line Tools or Xcode, Swift 6.1 or newer, Git, Make, Python 3.9+ and jq. A first build needs network access for the pinned GRDB dependency. From the repository root run `make verify` before handoff.

| Command | What it checks |
| --- | --- |
| `make test` | Reference fixtures, Swift tests, temporary SQLite stores and both signed app builds. No app launch. |
| `make test-ui` | Native controls and persisted state across two processes. |
| `make test-visual` | Repeats the native workflow with screenshot capture. Prints the path to the HTML report. |
| `make verify` | Runs all three in order. A failure stops the run and reports which checks remain. |

The test app activates its own windows. Leave them alone while the checks run. Events and view captures stay inside the app. No Accessibility, Screen Recording, Automation or Full Disk Access grant is needed. A missing GUI session, inactive app, missing control, timeout, unexpected exit or mismatch fails the run. Use a logged-in Mac if the current environment cannot run the UI.

## Native regression checks

[The runner](native.py) launches the signed **Abacus UI Tests** bundle built from the app sources with `ABACUS_UI_TEST`. This build only accepts a UUID for its temporary store under the `com.mingyexia.abacus.uitests` sandbox. Dev and stable store selection is compiled out. The second process reuses the UUID and removes the temporary store after verification. Failed runs may leave synthetic files in the test container’s temporary directory.

[The workflow](../Sources/AbacusApp/NativeChecks.swift) adds and removes rows, opens the native calendar, clicks two days in the preceding month with `3000.` still in the field, then finishes the amount and moves focus away. It checks the draft and database before saving, rejects fractional cents and corrects the entry. Everyday and Reserve total $4,251.25. Returning from replacement review and changing Everyday to $975.26 gives $3,976.01.

The dashboard starts with an empty history and shows a single point after the first save. The workflow adds a $100.00 snapshot on February 29, 2020 and a negative $25.75 snapshot on March 31, 2021. It verifies the history dates and exact amounts before and after relaunch. Today’s corrected $3,976.01 snapshot remains current. Selecting a history date leaves the database intact.

With a draft open, Quit can be blocked by the modal sheet or cancelled in the discard alert. The draft must remain editable. Check both choices in the Cancel alert, discard, quit normally and confirm the exact date, rows and total after restart.

To prove the failure path locally, run each command separately. The first deliberately crashes only the UI test process and may trigger the macOS crash reporter. Both commands must exit nonzero. Then rerun `make verify` without the fault.

```sh
ABACUS_FAULT=crash make verify
ABACUS_FAULT=total make verify
```

## Review before handoff

Open the printed `build/Verification/test-visual/<run>/index.html`. Inspect first launch, the single-point dashboard, history with irregularly spaced points, the editor, validation and replacement review at both widths in light and dark mode. Compare all 24 images with the [design system](../docs/decisions/design-system.md). Check focus, alignment, scrolling, labels, contrast, signs and cents. Capture additional changed states separately. Generating the report leaves visual review pending.

Review the interaction and relaunch logs for **both** runs under `build/Verification/`. Each diagnostics file includes standard error and a time- and PID-filtered unified log query for warnings, runtime issues, errors and faults. Check any test app crashes in Console. Investigate warnings and failures and repeat affected checks after fixes. Record build, OS, report path, inspected states, findings and any skipped checks. Keep reports out of Git.

## GitHub Actions

The [Tests workflow](../.github/workflows/tests.yml) runs `make verify` on macOS 15 and uploads the synthetic report and logs as **abacus-verification**. Download and extract the artifact to inspect it. Require **Abacus tests** to succeed on the latest PR commit before merging. Queued, skipped, cancelled or unavailable jobs leave verification incomplete.

If GitHub fails to allocate a runner, open **Actions → Tests**, select the run for the PR head and choose **Re-run failed jobs** or **Re-run all jobs**. Alternatively run `gh run rerun RUN_ID` and `gh run watch RUN_ID --exit-status`. Wait for capacity and check that the verification step actually ran. Investigate test failures before retrying.

## Noninteractive coverage

The [example checker](check-examples.jq) recalculates each result from the inputs and fails on a mismatch. It uses only synthetic data from [examples.json](examples.json).

Swift Testing loads both net-worth fixtures directly and checks integer-cent calculations, dates, locale input, account identities and range boundaries. Editor tests cover blank new dates, explicit exclusions, validation order and changes that leave totals equal. Temporary SQLite databases cover migrations, rollback, failed reads, locked writes, duplicate and stale saves, backdating, replacement, restart and Dev/stable isolation. Run `swift test --filter productionExamples` to isolate the fixture adapter.

`make test` also builds Debug and Release under `build/Check/`, verifies signatures, sandbox entitlements and bundle identifiers, and never launches either app. The first build may download packages. Keep `check-examples` independent of Swift. When adding calculations, load matching JSON cases directly, require at least one match and report IDs and expected and actual values. Verify that a one-cent production error fails the suite and restore the calculation.

## Manual checks

Follow the [acceptance matrix](../docs/specs/001-full-account-snapshots-and-current-net-worth.md#7-delivery-and-verification) using synthetic data. Record macOS version, build, steps and outcomes. Start with `make dev`. For a clean profile or stable upgrade test use a disposable macOS account. Never use a personal database for destructive testing.

Check disconnected cold launch, save and restart, backdated entries, correction review, cancellation, quitting while editing and recovery from interruption. Inspect permissions and network activity during a connected run as well. Check entry using the on-screen controls. Try long labels, signed amounts, both appearances, Increase Contrast and resizing. Verify Dev and an installed stable build side by side. Cover cases beyond the scripted workflow manually.

## Adding cases

- **Bug fixes** — Reproduce the bug with a failing test first. Keep the case after the fix. For import or persistence bugs, exercise the affected workflow with synthetic files or a temporary database.
- **Calculations** — Use fixed dates and integer cents. Compute expected values independently and include boundary cases. For example, the FIRE case with a missing June counts ten $100 months, one $200.04 month and one $0 month. That gives $1,200.04 in spending and a $30,001 target. A net worth of $15,000.50 reaches 50%.
- **Tax rules** — Record the tax year, jurisdiction and official source for each rule. Check amounts just below, at and above thresholds. Test balance due, penalty risk and missing inputs separately.

Keep real account balances, tax documents and spreadsheet exports out of the repo and CI logs.
