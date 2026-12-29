# Testing

- Run `make test` from the repository root after changes. Report which checks ran and any gaps in coverage.
- When introducing app code, connect its tests to `make test` and GitHub Actions as described in [the testing guide](tests/README.md).
- Cover new or changed calculations with independently verified results and boundary cases. Run applicable [JSON examples](tests/examples.json) against the production code.
- For bug fixes, first reproduce the failure in a test and keep it as a regression test.
- Use only synthetic financial data in tests and fixtures.
