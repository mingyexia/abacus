# Abacus

Abacus is a personal finance app designed to run entirely offline on one computer. It will bring net worth, progress toward financial independence and early retirement (FIRE), and tax withholding estimates together in one place.

## Planned first version

The repository contains the project intent, design decisions and reference tests. There’s no app to run yet.

- **Net worth** — Import historical totals from spreadsheets, record a snapshot of all accounts, or update one balance at a time. The dashboard will show net worth over time and current wealth by account type.
- **FIRE progress** — Compare total net worth with a target of 25 times the spending recorded across the 12 most recent completed months with data. Chart how the target and the percentage reached change over time.
- **Tax planning** — Use a separate view to project 2026 US federal and California income taxes for a single filer. Compare expected withholding with projected tax and flag potential underpayment penalties separately from any balance due.

Abacus will keep the live database and calculations on the Mac. It will use manual entries, CSV imports and bundled tax rules. Users can save unencrypted backups to a local folder that Dropbox syncs separately.

## Documentation

[`docs/intent/`](docs/intent/) describes what Abacus should do and why. Give each new brief the next number and a short description, such as `002-short-description.md`.

- [001 — Net worth, FIRE, and tax planning](docs/intent/001-net-worth-fire-and-tax-planning.md) — The problem, intended workflows and first-version constraints.

[`docs/decisions/`](docs/decisions/) records technical and design choices, their rationale and tradeoffs. Name each document after its topic.

- [Tech stack](docs/decisions/tech-stack.md) — Native macOS app, calculations, storage, backups and testing.
- [Design system](docs/decisions/design-system.md) — Pacific colors, dashboard layout, charts and keyboard-friendly data entry.

## Automated tests

Run `make test` from the repository root with Make and [jq](https://jqlang.org/) installed. The checks run offline. [GitHub Actions](.github/workflows/tests.yml) runs the same command on pushes and pull requests.

**Current coverage** is the arithmetic in six [synthetic examples](tests/examples.json) for net worth, FIRE and withholding. The checks catch inconsistencies in those examples. App regression coverage starts when the app runs against them. The withholding examples take projected tax as an input, so they do not verify tax rules or penalties.

See the [testing guide](tests/README.md) for how to connect the first app tests and add regression cases.

## License

[MIT](LICENSE)
