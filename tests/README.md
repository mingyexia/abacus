# Testing Abacus

Run `make test` from the repository root. The [example checker](check-examples.jq) recalculates each result from the inputs and fails on a mismatch. It uses only synthetic data from [examples.json](examples.json).

## Connect the app when you choose a stack

1. Add a test in the app's own framework that reads the JSON examples for each implemented calculation. Pass each `input` to the production calculation and compare its output with the stored `expected` fields. Report the case `id` on failure. Fail if the test finds no matching cases.
2. Add the framework's test command to the `test` target in the [Makefile](../Makefile) and update the coverage message. Keep `check-examples` as a prerequisite. Add any runtime setup to the [workflow](../.github/workflows/tests.yml) before `make test`.
3. Confirm that changing a production result by one cent makes the test fail, then restore the calculation. The app tests should read the expected values directly, without calling the jq checker.

## Adding cases

- **Bug fixes** — Reproduce the bug with a failing test first. Keep the case after the fix. For import or persistence bugs, exercise the affected workflow with synthetic files or a temporary database.
- **Calculations** — Use fixed dates and integer cents. Compute expected values independently and include boundary cases. For example, the FIRE case with a missing June counts ten $100 months, one $200.04 month and one $0 month. That gives $1,200.04 in spending and a $30,001 target. A net worth of $15,000.50 reaches 50%.
- **Tax rules** — Record the tax year, jurisdiction and official source for each rule. Check amounts just below, at and above thresholds. Test balance due, penalty risk and missing inputs separately.

Keep real account balances, tax documents and spreadsheet exports out of the repo and CI logs.
